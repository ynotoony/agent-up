# Input: 票 JSON 与门类型参数（ticket-ops 三门 close/deps/open-body＋verify-contract 两门 record-only/verification）。
# Output: 静默判读结果（退出码＋stdout 裁决令牌/字段值；合同报文归调用方 ticket-ops.sh/verify-contract.sh 输出）。
# Pos: agent-up/scripts/jv_ticket_check.py——json-validator.py ticket-check 族模块。
"""json-validator.py ticket-check 族：ticket-ops 收口/领取/开票门＋verify-contract 谓词门（票 290 拆分；非独立入口）.

ticket-ops 三门（close/deps/open-body）报文为 ticket-ops.sh 合同输出；
verify-contract 两门（record-only/verification，票 318）静默判读：结果经退出码与
stdout 裁决令牌/字段值承载，合同报文归调用方 verify-contract.sh 输出。
"""
import json
import sys

# 本模块由 json-validator.py（薄 CLI）在同进程内 import；共享严格 JSON 加载
# （StrictJSONError／_strict_load／_load_json_file）留在入口模块，本模块经

from __main__ import _load_json_file


def ticket_check_close(ticket_path, tid):
    """flip-to-done gate: task ticket body must carry a non-empty actual_time."""
    body = _load_json_file(ticket_path, lambda exc: sys.stderr.write(
        f"ticket-ops: FAIL: 票 {tid} 收口缺 actual_time：票本体不可读或非合法 JSON: {ticket_path}（{exc}）——票 100\n"))
    if body is None:
        return 1

    if not isinstance(body, dict):
        sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 收口缺 actual_time：票本体顶层须为 JSON object——票 100\n")
        return 1

    if body.get("kind") == "request":
        return 0  # request 票不校验；缺 kind/未知 kind 按 task 严检（fail-closed）

    value = body.get("actual_time")
    if not isinstance(value, str) or not value.strip():
        sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 收口缺 actual_time：task 票收口须填 actual_time（净工时口径，实际完成时间；会话段累计减中断段，测量基础随票 Checkpoint 落盘）——票 100\n")
        return 1

    return 0


def ticket_check_deps(ticket_path, index_path, tid):
    """take gate: task ticket blocked_by entries must exist in the index and be done."""
    body = _load_json_file(ticket_path, lambda exc: sys.stderr.write(
        f"ticket-ops: FAIL: 票 {tid} 领取预检失败：票本体不可读或非合法 JSON: {ticket_path}（{exc}）——blocked_by 完整性门\n"))
    if body is None:
        return 1

    if not isinstance(body, dict):
        sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 领取预检失败：票本体顶层须为 JSON object——blocked_by 完整性门\n")
        return 1

    if body.get("kind") == "request":
        return 0  # request 票无 blocked_by，不校验；缺 kind/未知 kind 按 task 严检

    blocked = body.get("blocked_by")
    if not isinstance(blocked, list):
        sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 领取预检失败：task 票本体 blocked_by 须为数组（schema 口径）——blocked_by 完整性门\n")
        return 1

    index = _load_json_file(index_path, lambda exc: sys.stderr.write(
        f"ticket-ops: FAIL: 票 {tid} 领取预检失败：索引不可读或非合法 JSON: {index_path}（{exc}）——blocked_by 完整性门\n"))
    if index is None:
        return 1
    if not isinstance(index, dict):
        sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 领取预检失败：索引顶层须为 JSON object（实际 {type(index).__name__}）——blocked_by 完整性门\n")
        return 1

    status_by_id = {}
    for entry in index.get("issues", []):
        if isinstance(entry, dict) and isinstance(entry.get("id"), str):
            status_by_id[entry["id"]] = entry.get("status")

    problems = []
    for dep in blocked:
        if not isinstance(dep, str):
            continue
        st = status_by_id.get(dep)
        if st is None:
            problems.append(f"blocked_by 引用票不存在（索引零命中）: {dep}")
        elif st != "done":
            problems.append(f"blocked_by 引用票未完成（status={st}）: {dep}")

    if problems:
        for p in problems:
            sys.stderr.write(f"ticket-ops: FAIL: 票 {tid} 领取被拒：{p}——零写入（fail-closed，blocked_by 完整性门）\n")
        return 1

    return 0


def ticket_check_open_body(ticket_path, want_id):
    """open gate: body id must match --id; reason fields must be non-empty.

    ready 档 verification 整串拒收 --suite all（字符串/字符串数组/对象数组/对象同口径，
    对齐 planned 档成本门；只拒该串，不改其他 verification 形态语义）。
    """
    body = _load_json_file(ticket_path, lambda exc: sys.stderr.write(
        f"ticket-ops: FAIL: 无法读取文件: {exc}\n"))
    if body is None:
        return 1

    problems = []

    got_id = body.get("id", "")
    if got_id != want_id:
        problems.append(f"本体 id 字段（{got_id!r}）与 --id 参数（{want_id!r}）不一致（票 79 兜底，防校验错文件）")

    reason_fields = ["complexity_reason", "priority_reason"]
    for fld in reason_fields:
        val = body.get(fld)
        if val is not None:
            if not isinstance(val, str) or not val.strip():
                problems.append(f"{fld} 须为非空字符串（票 79 理由非空断言）: {val!r}")

    verification = body.get("verification")
    if verification is not None and "--suite all" in json.dumps(verification, ensure_ascii=False):
        problems.append(
            "verification 不得含 --suite all（全量只在收口 verify-full 跑一次；改用 --suite verify 或点名套件）"
        )

    if problems:
        sys.stderr.write("ticket-ops: FAIL: " + "；".join(problems) + "\n")
        return 1

    sys.stderr.write(f"ticket-ops: OK: 本体校验通过（id={got_id}；理由非空通过）\n")
    return 0


# ============================================================
# verify-contract.sh 谓词门（verify-contract 去 jq 化承载）

# verification 对象七字段允许集（与 ticket-record.schema.json verification 条目一致）
_VERIFY_ALLOWED_KEYS = frozenset(
    ("name", "description", "check", "expect", "expect_exit", "fail_msg")
)


def ticket_check_record_only(ticket_path):
    """verify-contract record_only 门：纯记录例外配套判读.

    退出码：0＝record_only 在场且合法（stdout 输出 reason 原文）；1＝record_only
    在场但不合约束（恰为单键 reason 的对象、reason 非空白字符串、verification
    为字符串 "N/A"，任一不过即 1）；3＝record_only 不在场（走普通任务校验）；
    2＝输入不可读、非合法 JSON 或顶层非对象（fail-closed）。
    """
    data = _load_json_file(ticket_path, lambda exc: sys.stderr.write(
        f'verify-contract: FAIL: 无法读取或解析票 JSON: {ticket_path}（{exc}）\n'))
    if data is None:
        return 2

    if not isinstance(data, dict):
        return 2

    if 'record_only' not in data:
        return 3

    record_only = data['record_only']
    if not isinstance(record_only, dict) or set(record_only.keys()) != {'reason'}:
        return 1

    reason = record_only.get('reason')
    if not isinstance(reason, str) or not reason.strip():
        return 1

    if data.get('verification') != 'N/A':
        return 1

    print(reason)
    return 0


def _verification_items_ok(items):
    """verification 对象数组逐条七字段约束（语义对照原 jq 谓词，票 318）.

    允许集外零未知键；name/check 非空白字符串；expect/expect_exit 恰具其一；
    expect 非空白字符串；expect_exit 非负整数（int 形态收窄：浮点字面量与
    指数形态拒收，较原 jq floor 语义只严不松）；description/fail_msg 在场须字符串。
    """
    for item in items:
        if set(item.keys()) - _VERIFY_ALLOWED_KEYS:
            return False

        for field in ('name', 'check'):
            value = item.get(field)
            if not isinstance(value, str) or not value.strip():
                return False

        has_expect = 'expect' in item
        has_expect_exit = 'expect_exit' in item
        if has_expect == has_expect_exit:
            return False

        if has_expect:
            value = item['expect']
            if not isinstance(value, str) or not value.strip():
                return False
        else:
            value = item['expect_exit']
            if isinstance(value, bool) or not isinstance(value, int) or value < 0:
                return False

        for field in ('description', 'fail_msg'):
            if field in item and not isinstance(item[field], str):
                return False

    return True


def ticket_check_verification(ticket_path):
    """verify-contract verification 形态门：stdout 输出裁决令牌，恒 exit 0.

    裁决令牌（形态判定语义对照原 jq 判读链，票 318）：
      missing｜null｜string-na｜string-legacy｜array-empty｜array-strings-blank｜
      array-strings-legacy｜array-mixed｜boolean｜number｜object｜
      objects-ok｜objects-bad（objects-* 含逐条七字段约束判读）。
    退出码：0＝分析完成（结果见令牌）；2＝输入不可读、非合法 JSON 或顶层非
    对象（fail-closed）。
    """
    data = _load_json_file(ticket_path, lambda exc: sys.stderr.write(
        f'verify-contract: FAIL: 无法读取或解析票 JSON: {ticket_path}（{exc}）\n'))
    if data is None:
        return 2

    if not isinstance(data, dict):
        return 2

    if 'verification' not in data:
        print('missing')
        return 0

    verification = data['verification']
    if verification is None:
        print('null')
        return 0

    if isinstance(verification, str):
        print('string-na' if verification == 'N/A' else 'string-legacy')
        return 0

    if isinstance(verification, list):
        if len(verification) == 0:
            print('array-empty')
        elif all(isinstance(item, str) for item in verification):
            if all(item.strip() for item in verification):
                print('array-strings-legacy')
            else:
                print('array-strings-blank')
        elif all(isinstance(item, dict) for item in verification):
            if _verification_items_ok(verification):
                print('objects-ok')
            else:
                print('objects-bad')
        else:
            print('array-mixed')
        return 0

    if isinstance(verification, bool):
        print('boolean')
    elif isinstance(verification, (int, float)):
        print('number')
    else:
        print('object')
    return 0
