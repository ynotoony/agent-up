#!/usr/bin/env python3
# Input: 子命令与参数（ticket/grade/json/run 等族入口＋schema/票/记录文件路径；族实现在同目录 jv_*.py）。
# Output: 校验/定级/操作结果报文与退出码（0 通过／1 校验失败／2 用法或环境错误）。
# Pos: agent-up/scripts/json-validator.py——脚本层唯一 JSON 引擎。
"""JSON engine for agent-up scripts (票 227 F3：脚本层唯一 JSON 引擎).

Entry points:
- ticket: Validate ticket JSON against schema (strict parse: duplicate keys and
  NaN/Infinity/-Infinity literals are invalid input)
- grade: Grade ticket complexity (the profile .md argument is interface-reserved:
  all countable criteria come from the ticket body, the file is not read)
- run: Validate/seal run records and compute stats
- json: Generic JSON operations (get/type/fields/len/pick/count-key/rows/set) for
  the shell script layer — the single JSON engine replacing embedded python
  heredocs and awk JSON parsing; rows prints one TAB-separated line per array
  element (check-stale-claims.sh index/ledger consumption); set is the
  record-layer field rewrite serializer (pure function, atomic replace belongs
  to record-store.sh)
- ticket-check: ticket-ops.sh gates (close/deps/open-body) and
  verify-contract.sh predicate gates (record-only/verification; result via
  exit code and stdout deciding token, contract messages owned by the caller)
- contract: dispatch-contract TICKET_ID extraction (worktree-add.sh)
- schema: validate a JSON document against a draft-07 subset schema
  (type/const/enum/pattern/minLength/minItems/required/properties/
  additionalProperties/items/allOf/oneOf/anyOf/if-then; path-stamped failures)
- help: print usage to stderr; aliases -h/--help (exit 0)

七族实现下沉同目录模块（票 290）：jv_ticket.py（ticket schema 解释器）、jv_grade.py、
jv_run.py、jv_json_ops.py、jv_ticket_check.py、
jv_contract.py；本件只保留薄 CLI 与共享严格 JSON 加载（StrictJSONError／_strict_load／
_load_json_file），模块经 from __main__ import 复用同一加载实现。CLI 参数面、逐行输出与
退出码不变。schema 模式（票 321）为通用子集校验器：本件内联实现，零业务字段名。

Exit codes:
  0 = operation completed (含 BrokenPipeError：下游管道提前关闭按完成处理，不报失败)
  1 = validation failed or invalid input (含 KeyboardInterrupt：Ctrl-C 中断按失败退出)
      (3 = path/element miss, json ops only)
  2 = usage error, missing dependencies, or non-standard JSON document in json ops
      (NaN/Infinity/-Infinity literals, duplicate keys in one object)
"""

import sys
import os
import json
import re
import tempfile
from datetime import datetime
from collections import defaultdict


# ============================================================
# Shared strict JSON loading（共享加载留在薄 CLI，七族模块复用同一实现）


class StrictJSONError(json.JSONDecodeError):
    """非标准 JSON：NaN/Infinity/-Infinity 字面量或同一对象内重复键。

    继承 JSONDecodeError，既有调用方的 except json.JSONDecodeError 分支照常把它
    判为非法 JSON；json 通用操作面把它映射为 exit 2。
    """

    def __init__(self, message):
        super().__init__(message, '', 0)


def _reject_json_constant(name):
    raise StrictJSONError(f'非标准 JSON 字面量: {name}')


def _reject_duplicate_keys(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise StrictJSONError(f'同一对象内重复键: {key}')
        obj[key] = value
    return obj


def _strict_load(fp):
    """json.load 的严格形态：拒绝 NaN/Infinity/-Infinity 与重复键。"""
    return json.load(fp, parse_constant=_reject_json_constant,
                     object_pairs_hook=_reject_duplicate_keys)


def _load_json_file(path, on_error, strict=False):
    """单一 JSON 文件读取器（票 280：四处 open+load+FAIL 副本收敛于此）。

    读取并解析 path；失败时调用 on_error(exc) 由调用方输出既有合同报文，
    返回 None（调用方据此 return 1 / sys.exit(1)）。strict=True 时经
    _strict_load（拒绝 NaN/Infinity/-Infinity 与重复键），缺省保持 json.load
    既有语义（四处 ticket-check 门的行为不变）。
    """
    try:
        with open(path, 'r', encoding='utf-8') as handle:
            return _strict_load(handle) if strict else json.load(handle)
    except (IOError, json.JSONDecodeError) as exc:
        on_error(exc)
        return None


# ============================================================
# schema mode（draft-07 子集通用校验器；零业务字段名）

_SCHEMA_TYPE_NAMES = {
    'object': '对象',
    'array': '数组',
    'string': '字符串',
    'number': '数值',
    'integer': '整数',
    'boolean': '布尔',
    'null': '空值',
}


def _schema_json_type(value):
    """JSON 值的类型名（布尔先于整数判定；整数与浮点分列）。"""
    if value is None:
        return 'null'
    if isinstance(value, bool):
        return 'boolean'
    if isinstance(value, int):
        return 'integer'
    if isinstance(value, float):
        return 'number'
    if isinstance(value, str):
        return 'string'
    if isinstance(value, list):
        return 'array'
    if isinstance(value, dict):
        return 'object'
    return 'unknown'


def _schema_type_ok(value, expected):
    actual = _schema_json_type(value)
    if expected == 'number':
        return actual in ('integer', 'number')
    if expected == 'integer':
        return actual == 'integer'
    return actual == expected


def _schema_equal(left, right):
    """JSON 语义相等：布尔不冒充整数，整数与浮点按数值互通。"""
    left_type = _schema_json_type(left)
    right_type = _schema_json_type(right)
    if {left_type, right_type} == {'integer', 'number'}:
        return left == right
    if left_type != right_type:
        return False
    if left_type == 'array':
        return len(left) == len(right) and all(
            _schema_equal(a, b) for a, b in zip(left, right))
    if left_type == 'object':
        return set(left) == set(right) and all(
            _schema_equal(left[key], right[key]) for key in left)
    return left == right


def _schema_repr(value):
    text = json.dumps(value, ensure_ascii=False)
    return text if len(text) <= 80 else text[:77] + '...'


def _schema_path(parent, segment):
    """字段路径：根为 (root)，对象键用点连接，数组下标用方括号。"""
    if isinstance(segment, int):
        return '%s[%d]' % (parent, segment)
    if parent == '(root)':
        return segment
    return '%s.%s' % (parent, segment)


def _schema_validate(value, schema, path, errors):
    """按 draft-07 子集递归校验，把 (字段路径, 原因) 收集进 errors。"""
    if not isinstance(schema, dict):
        return

    expected = schema.get('type')
    if expected is not None:
        types = expected if isinstance(expected, list) else [expected]
        if not any(_schema_type_ok(value, item) for item in types):
            errors.append((path, '须为%s（JSON Schema type: %s）: %s' % (
                '/'.join(_SCHEMA_TYPE_NAMES.get(item, item) for item in types),
                '|'.join(types), _schema_repr(value))))
            return

    if 'const' in schema and not _schema_equal(value, schema['const']):
        errors.append((path, '须为常量 %s: %s' % (
            _schema_repr(schema['const']), _schema_repr(value))))

    if 'enum' in schema and not any(
            _schema_equal(value, choice) for choice in schema['enum']):
        errors.append((path, '越枚举（允许 %s）: %s' % (
            _schema_repr(schema['enum']), _schema_repr(value))))

    if isinstance(value, str):
        pattern = schema.get('pattern')
        if pattern is not None and re.search(pattern, value) is None:
            errors.append((path, '不合模式 %s: %s' % (pattern, _schema_repr(value))))
        min_length = schema.get('minLength')
        if min_length is not None and len(value) < min_length:
            errors.append((path, '长度不足（minLength: %d，实际 %d）' % (
                min_length, len(value))))

    if isinstance(value, list):
        min_items = schema.get('minItems')
        if min_items is not None and len(value) < min_items:
            errors.append((path, '元素不足（minItems: %d，实际 %d）' % (
                min_items, len(value))))
        items = schema.get('items')
        if isinstance(items, list):
            for index, item_schema in enumerate(items):
                if index < len(value):
                    _schema_validate(value[index], item_schema,
                                     _schema_path(path, index), errors)
        elif isinstance(items, dict):
            for index, element in enumerate(value):
                _schema_validate(element, items, _schema_path(path, index), errors)

    if isinstance(value, dict):
        required = schema.get('required')
        if isinstance(required, list):
            for key in required:
                if key not in value:
                    errors.append((path, '缺必备字段: %s' % key))
        properties = schema.get('properties')
        if isinstance(properties, dict):
            for key, subschema in properties.items():
                if key in value:
                    _schema_validate(value[key], subschema,
                                     _schema_path(path, key), errors)
        additional = schema.get('additionalProperties', True)
        known = set(properties) if isinstance(properties, dict) else set()
        for key in value:
            if key in known:
                continue
            if additional is False:
                if path == '(root)':
                    errors.append((path, '含 schema 未定义的顶层字段: %s' % key))
                else:
                    errors.append((path, '含 schema 未定义的键: %s' % key))
            elif isinstance(additional, dict):
                _schema_validate(value[key], additional,
                                 _schema_path(path, key), errors)

    all_of = schema.get('allOf')
    if isinstance(all_of, list):
        for subschema in all_of:
            _schema_validate(value, subschema, path, errors)

    # oneOf/anyOf 分支语义。此前校验器只认 allOf，schema 里 acceptance／
    # verification／checkpoint 的分支定义整块不执行——非法形态静默通过（两个
    for _keyword, _exactly_one in (('oneOf', True), ('anyOf', False)):
        _branches = schema.get(_keyword)
        if not isinstance(_branches, list):
            continue
        _matched = 0
        _branch_errors = []
        for _subschema in _branches:
            _probe = []
            _schema_validate(value, _subschema, path, _probe)
            if _probe:
                _branch_errors.append(_probe)
            else:
                _matched += 1
        if _matched == 0:
            errors.append((path, '%s 无一分支通过（%d 个分支全不符）: %s' % (
                _keyword, len(_branches), _schema_repr(value))))
            for _index, _probe in enumerate(_branch_errors):
                for _sub_path, _reason in _probe:
                    errors.append((_sub_path, '%s 分支 %d: %s' % (
                        _keyword, _index + 1, _reason)))
        elif _exactly_one and _matched > 1:
            errors.append((path, '%s 命中 %d 个分支（须恰为一个）: %s' % (
                _keyword, _matched, _schema_repr(value))))

    condition = schema.get('if')
    if isinstance(condition, dict):
        condition_errors = []
        _schema_validate(value, condition, path, condition_errors)
        branch = 'then' if not condition_errors else 'else'
        if isinstance(schema.get(branch), dict):
            _schema_validate(value, schema[branch], path, errors)


def validate_json_schema(schema_path, target_path):
    """schema 模式入口：逐条打印失败（stderr，exit 1）或打印通过行（stdout，exit 0）。"""
    def _loader(path):
        def _on_error(exc):
            print('schema: FAIL: %s: 无法读取或解析: %s' % (path, exc),
                  file=sys.stderr)
        return _load_json_file(path, _on_error)

    schema = _loader(schema_path)
    if schema is None:
        return 1
    target = _loader(target_path)
    if target is None:
        return 1
    if not isinstance(schema, dict):
        print('schema: FAIL: %s: schema 顶层须为对象' % schema_path,
              file=sys.stderr)
        return 1
    errors = []
    _schema_validate(target, schema, '(root)', errors)
    if errors:
        for path, reason in errors:
            print('schema: FAIL: %s: %s' % (path, reason), file=sys.stderr)
        return 1
    print('schema: PASS: %s 符合 %s' % (target_path, os.path.basename(schema_path)))
    return 0


# ============================================================
# Family modules（七族各成同目录模块；缺件 fail-closed exit 2）

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
# 同目录族模块 import 不落 __pycache__（包闭合性检查 20 与只读安装面要求；不影响任何输出）
sys.dont_write_bytecode = True

try:
    from jv_contract import contract_ticket_id
    from jv_grade import grade_ticket, grade_tickets_batch
    from jv_json_ops import (
        json_count_key,
        json_fields,
        json_get,
        json_len,
        json_pick,
        json_rows,
        json_set,
        json_type,
    )
    from jv_run import seal_run_record, stats_run_records
    from jv_ticket import validate_ticket
    from jv_ticket_check import (
        ticket_check_close,
        ticket_check_deps,
        ticket_check_open_body,
        ticket_check_record_only,
        ticket_check_verification,
    )
except ImportError as _import_error:
    sys.stderr.write(
        'json-validator: FAIL: 安装闭包不完整（同目录模块缺失）: %s\n' % _import_error
    )
    sys.exit(2)


# ============================================================
# CLI interface


def print_usage():
    """Print usage information."""
    print("""用法: python3 json-validator.py <mode> [options]

模式:
  ticket <schema> <ticket.json> [--new-ticket|--plan-ticket|--five-face]
      验证任务票 JSON 是否符合 schema；两门互斥（票 328 分档）：
      --new-ticket  ready 档重门（open 授权路径与 authorize 共用）；
      --plan-ticket planned 档轻门（只断言目标/缘由/范围/完成口径/依据五面
                    在场非空，跳过 schema 必填与重门——计划态零门禁）
      退出码: 0=通过, 1=不合规, 2=用法

  grade <profile.md> <ticket.json> [...]
      评估任务票复杂度并输出建议
      退出码: 0=完成

  run seal <record.json>
      封存运行记录（校验＋刷新机械字段）
      环境变量: RR_UPDATED_AT, RR_VCS_REF, RR_FP, RR_MF
      退出码: 0=通过, 1=不合规

  run stats <records-dir> [--since YYYY-MM-DD]
      汇总运行记录统计（只统计截止日当日及之后的新卡；缺省截止日
      2026-12-02，--since 覆盖；历史卡列清单排除并注明原因）
      退出码: 0=完成, 1=计入卡坏 JSON/坏 usage 或无法判定日期, 2=用法或截止日不合口径

  json get <src|-> <path> [default] | json type <src|-> <path> |
  json fields <src|-> <field>... | json len <src|-> <path> [default] |
  json pick <src|-> <array_path> <k> <v> [...] [field] | json count-key <src|-> <key> |
  json rows <src|-> <array_path> <field>... |
  json set <src|-> <dotted.path> <json-value>
      通用 JSON 操作面（脚本层唯一 JSON 引擎；src='-' 读 stdin；json rows 数字组
      逐元素按字段输出 TAB 分列一行（缺字段空单元；路径缺失 3、值非数组/元素非
      对象 1），供 check-stale-claims 以行式消费索引条目；json set 为
      记录层字段级改写序列化面：输出 ensure_ascii=False＋indent=2＋末尾换行，
      纯函数零写入，原子替换归 record-store.sh）
      退出码: 0=完成, 3=路径/元素未命中, 2=用法, 1=输入不可读或非合法 JSON

  ticket-check <close|deps|open-body> [args]
      ticket-ops.sh 收口/领取/开票门（报文为 ticket-ops 合同输出）
      退出码: 0=通过, 1=不过

  ticket-check record-only <ticket.json>
      verify-contract.sh record_only 配套门（票 318）：stdout 输出 reason 原文
      退出码: 0=在场且合法, 1=在场不合约束, 3=不在场, 2=输入不可读

  ticket-check verification <ticket.json>
      verify-contract.sh verification 形态门（票 318）：stdout 输出裁决令牌
      （missing/null/string-na/string-legacy/array-empty/array-strings-blank/
      array-strings-legacy/array-mixed/boolean/number/object/objects-ok/objects-bad）
      退出码: 0=分析完成, 2=输入不可读或非合法 JSON

  contract ticket-id <contract-file>
      派发合同 TICKET_ID 提取（JSON 键或 {{TICKET_ID}} 模板节）
      退出码: 0=完成（值可能为空）, 1=文件不可读

  schema <schema.json> <target.json>
      按 draft-07 子集校验目标 JSON（type/const/enum/pattern/minLength/
      minItems/required/properties/additionalProperties/items/allOf/oneOf/
      anyOf/if-then）；
      失败逐条打印 schema: FAIL: <字段路径或 (root)>: <原因>
      退出码: 0=通过, 1=不合规或文件不可读/非合法 JSON, 2=用法

示例:
  python3 json-validator.py ticket \\
      agent-up/references/schemas/ticket-record.schema.json \\
      facts/requirements/tickets/160-python-validator-module.json

  python3 json-validator.py grade \\
      agent-up/references/protocol/complexity-profile.md \\
      facts/requirements/tickets/*.json

  RR_UPDATED_AT="2024-01-15T10:30" \\
  RR_VCS_REF="abc123" \\
  RR_FP="fp-v1:..." \\
  RR_MF="file1.txt\\nfile2.txt" \\
  python3 json-validator.py run seal facts/requirements/runs/20240115-t160impl.json

  python3 json-validator.py run stats facts/requirements/runs/
""", file=sys.stderr)


def main():
    """Main entry point."""
    if len(sys.argv) < 2:
        print_usage()
        sys.exit(2)

    mode = sys.argv[1]

    if mode == 'ticket':
        # 开票门分两档——缺省＝读取面校验；--new-ticket＝ready 档重门（open 授权
        # 路径与 authorize 共用）；--plan-ticket＝planned 档轻门（五面在场非空，零门禁）。
        gate = sys.argv[4] if len(sys.argv) == 5 else None
        if len(sys.argv) not in (4, 5) or (gate not in (None, '--new-ticket', '--plan-ticket', '--five-face')):
            print("用法: python3 json-validator.py ticket <schema> <ticket.json> [--new-ticket|--plan-ticket|--five-face]", file=sys.stderr)
            sys.exit(2)
        schema_path = sys.argv[2]
        ticket_path = sys.argv[3]
        sys.exit(validate_ticket(schema_path, ticket_path,
                                 new_ticket=(gate == '--new-ticket'),
                                 plan_ticket=(gate == '--plan-ticket'),
                                 five_face_only=(gate == '--five-face')))

    elif mode == 'grade':
        if len(sys.argv) < 4:
            print("用法: python3 json-validator.py grade <profile.md> <ticket.json> [...]", file=sys.stderr)
            sys.exit(2)
        profile_path = sys.argv[2]
        ticket_paths = sys.argv[3:]
        sys.exit(grade_tickets_batch(ticket_paths, profile_path))

    elif mode == 'run':
        if len(sys.argv) < 3:
            print("用法: python3 json-validator.py run <seal|stats> [args]", file=sys.stderr)
            sys.exit(2)

        submode = sys.argv[2]

        if submode == 'seal':
            if len(sys.argv) != 4:
                print("用法: python3 json-validator.py run seal <record.json>", file=sys.stderr)
                sys.exit(2)
            record_path = sys.argv[3]
            env_vars = {
                'RR_UPDATED_AT': os.environ.get('RR_UPDATED_AT', ''),
                'RR_VCS_REF': os.environ.get('RR_VCS_REF', ''),
                'RR_FP': os.environ.get('RR_FP', ''),
                'RR_MF': os.environ.get('RR_MF', '')
            }
            sys.exit(seal_run_record(record_path, env_vars))

        elif submode == 'stats':
            args = sys.argv[3:]
            records_dir = None
            since = None
            index = 0
            while index < len(args):
                if args[index] == '--since':
                    if index + 1 >= len(args):
                        print("用法: python3 json-validator.py run stats <records-dir> [--since YYYY-MM-DD]", file=sys.stderr)
                        sys.exit(2)
                    since = args[index + 1]
                    index += 2
                elif records_dir is None:
                    records_dir = args[index]
                    index += 1
                else:
                    print("用法: python3 json-validator.py run stats <records-dir> [--since YYYY-MM-DD]", file=sys.stderr)
                    sys.exit(2)
            if records_dir is None:
                print("用法: python3 json-validator.py run stats <records-dir> [--since YYYY-MM-DD]", file=sys.stderr)
                sys.exit(2)
            sys.exit(stats_run_records(records_dir, since))

        else:
            print(f"未知 run 子模式: {submode}", file=sys.stderr)
            print_usage()
            sys.exit(2)

    elif mode == 'json':
        if len(sys.argv) < 3:
            print("用法: python3 json-validator.py json <get|type|fields|len|pick|count-key|rows|set> [args]", file=sys.stderr)
            sys.exit(2)
        op = sys.argv[2]
        if op == 'get':
            sys.exit(json_get(sys.argv[3:]))
        elif op == 'type':
            sys.exit(json_type(sys.argv[3:]))
        elif op == 'fields':
            sys.exit(json_fields(sys.argv[3:]))
        elif op == 'len':
            sys.exit(json_len(sys.argv[3:]))
        elif op == 'pick':
            sys.exit(json_pick(sys.argv[3:]))
        elif op == 'count-key':
            sys.exit(json_count_key(sys.argv[3:]))
        elif op == 'rows':
            sys.exit(json_rows(sys.argv[3:]))
        elif op == 'set':
            sys.exit(json_set(sys.argv[3:]))
        else:
            print(f"未知 json 子命令: {op}", file=sys.stderr)
            print_usage()
            sys.exit(2)

    elif mode == 'ticket-check':
        if len(sys.argv) < 3:
            print("用法: python3 json-validator.py ticket-check <close|deps|open-body|record-only|verification> [args]", file=sys.stderr)
            sys.exit(2)
        sub = sys.argv[2]
        if sub == 'close' and len(sys.argv) == 5:
            sys.exit(ticket_check_close(sys.argv[3], sys.argv[4]))
        elif sub == 'deps' and len(sys.argv) == 6:
            sys.exit(ticket_check_deps(sys.argv[3], sys.argv[4], sys.argv[5]))
        elif sub == 'open-body' and len(sys.argv) == 5:
            sys.exit(ticket_check_open_body(sys.argv[3], sys.argv[4]))
        elif sub == 'record-only' and len(sys.argv) == 4:
            sys.exit(ticket_check_record_only(sys.argv[3]))
        elif sub == 'verification' and len(sys.argv) == 4:
            sys.exit(ticket_check_verification(sys.argv[3]))
        else:
            print(f"ticket-check {sub}: 参数个数不合合同", file=sys.stderr)
            print_usage()
            sys.exit(2)

    elif mode == 'contract':
        if len(sys.argv) == 4 and sys.argv[2] == 'ticket-id':
            sys.exit(contract_ticket_id(sys.argv[3]))
        print("用法: python3 json-validator.py contract ticket-id <contract-file>", file=sys.stderr)
        sys.exit(2)

    elif mode == 'schema':
        if len(sys.argv) != 4:
            print("用法: python3 json-validator.py schema <schema.json> <target.json>", file=sys.stderr)
            sys.exit(2)
        sys.exit(validate_json_schema(sys.argv[2], sys.argv[3]))

    elif mode in ['-h', '--help', 'help']:
        print_usage()
        sys.exit(0)

    else:
        print(f"未知模式: {mode}", file=sys.stderr)
        print_usage()
        sys.exit(2)


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except BrokenPipeError:
        sys.exit(0)
    except KeyboardInterrupt:
        sys.exit(1)
