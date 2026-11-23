# Input: 票本体 JSON 与两档开票门参数（--plan-ticket planned 轻门／--new-ticket ready 重门，票 328）。
# Output: 开票门校验报文（JSON stdout）与退出码（门禁结果承载于退出码与字段值）。
# Pos: agent-up/scripts/jv_ticket.py——json-validator.py ticket 族模块（票本体 schema 解释器，票 290 拆分）。
"""json-validator.py ticket 族：票本体 schema 解释器（票 290 拆分；非独立入口）.

含两档开票门（票 328），语义归 ticket-ops open／authorize：
  --plan-ticket planned 档轻门（五面在场非空，零门禁）；
  --new-ticket  ready 档重门（kind 枚举收窄＋七维 profile reason＋user_stories＋
                两段式意图与边界＋dispatch 节约等于 open 授权路径与 authorize 共用）。

票 329 两段式证据：ready 档不再要求结构化 verification，也不再要求「verification 与
scope 等数」；开工只写意图（intent: goal/why/design/decisions）与边界（boundaries:
must_change/may_change/wont_do/forbidden），收口按真实 diff 对账（evidence.covers，
越界与缺覆盖由 verify-contract.sh --coverage 与 ticket-ops 收口门裁决）。verification
在场时的形状校验（name/check 非空、expect 与 expect_exit 二选一）原样保留——旧形态票
读取面与收口面都不受影响。
"""
import re
import sys

# 本模块由 json-validator.py（薄 CLI）在同进程内 import；共享严格 JSON 加载
# （StrictJSONError／_strict_load／_load_json_file）留在入口模块，本模块经
# from __main__ import 复用同一实现，不复制第二份解析器。

from __main__ import _load_json_file


# 计划态档（planned）五面必填面：键＝票面字段，值＝可选替身（'或' 语义，在场其一即可）。
# 语义＝盘卡工作流的核心共性必有面：目标／缘由／范围提示／完成口径／依据。单源＝
# ticket-record.schema.json 的 x-tier-contract.planned.required（同一五面），本表为
# 机械执行用的固定映射（顺序与 x-tier-contract 一致，由 ticket-ops 套件守卫核对）。
PLANNED_TIER_REQUIRED = (
    ('goal', ()),
    ('priority_reason', ()),
    ('scope', ()),
    ('acceptance', ('verification', 'intent')),  # 票 329：两段式后意图节即完成口径
    ('context', ('origin',)),
)

# planned 档（票 328 第三轮修正 F1）：不设「禁带重门字段」障碍——计划卡多带字段无害（零门禁语义不变），
# 且升格路径正需要它们就地补齐：「最小五面卡 → 就地补重档字段 → authorize（即 ready）」是合法链路，
# 计划卡在未授权前携带部分重档字段不构成「半授权」：授权只看索引 status，不看卡面字段多少。
# 唯一硬约束仍是五面在场非空（_planned_tier_errs）。

def _planned_tier_errs(body):
    """planned 档五面在场断言（票 328）：只断言在场且非空，不校验条目格式。

    字符串 strip 后非空；数组非空且每项 strip 后非空。缺项即拒（零门禁＝不过度校验，
    但五面本身就是计划卡的全部信息——缺任一面则卡片无法脱离对话恢复上下文）。
    """
    errs = []
    for group in PLANNED_TIER_REQUIRED:
        primary, alts = group
        names = (primary,) + tuple(alts)
        present = None
        blank = ''
        for name in names:
            if name not in body:
                continue
            value = body[name]
            if isinstance(value, str) and value.strip():
                present = name
            elif isinstance(value, list) and value and all(
                (isinstance(item, str) and item.strip())
                or (isinstance(item, dict) and any(
                    isinstance(v, str) and v.strip() for v in item.values()
                ))
                for item in value
            ):
                present = name
            elif not blank:
                blank = name
            if present is not None:
                break
        if present is None and blank:
            errs.append(f'planned 档字段 {blank} 在场但为空（可为空数组/空白串）')
        elif present is None:
            errs.append(
                'planned 档缺必填面: ' + '/'.join(names)
                + '（计划态只需五面：目标 goal、缘由 priority_reason、范围提示 scope、'
                '完成口径 acceptance 或 verification、依据 context 或 origin）'
            )
    return errs


def validate_ticket(schema_path, ticket_path, new_ticket=False, plan_ticket=False,
                    five_face_only=False):
    """Validate ticket JSON against schema.

    Args:
        schema_path: Path to ticket-record.schema.json
        ticket_path: Path to ticket JSON file
        new_ticket: ready 档开票门（票 328：open 授权路径与 authorize 共用）
        plan_ticket: planned 档轻门（票 328：只断言五面在场非空，跳过 schema 必填与
            重门；两档互斥，同传即用法错误）
        five_face_only: 纯五面门（authorize 升格前的计划记忆面断言：只核五面在场非空，
            不禁重门字段——升格时本体已补齐重档）

    Returns:
        0 on success, 1 on validation failure
    """
    def _load_fail(exc):
        print(f"ticket-validate: FAIL: 无法读取文件: {exc}", file=sys.stderr)

    # schema 为受信规则数据件，按 json.load 既有语义读取（其文档面允许重复键：
    # expect_exit 在 verification oneOf 两分支各出现一次，严格键检会误判 schema 非法）；
    # 票本体是输入面，改走 _strict_load（拒绝 NaN/Infinity/-Infinity 与重复键）。
    schema = _load_json_file(schema_path, _load_fail)
    if schema is None:
        return 1
    body = _load_json_file(ticket_path, _load_fail, strict=True)
    if body is None:
        return 1

    errs = []

    def schema_string_valid(value, rules):
        if not isinstance(value, str):
            return False
        min_length = rules.get('minLength')
        if min_length is not None and len(value) < min_length:
            return False
        pattern = rules.get('pattern')
        return pattern is None or re.search(pattern, value) is not None

    # Type checks
    if not isinstance(body, dict):
        errs.append('根对象不是 object')
        print('ticket-validate: FAIL: JSON 不合 schema:', file=sys.stderr)
        for e in errs:
            print(f'  - {e}', file=sys.stderr)
        return 1

    # planned 档（票 328，第三轮修正 F1）：轻门只断言五面在场非空——不跑 schema 必填、
    # 不判 oneOf、不查 profile/七维 reason/user_stories/dispatch、不验 verification 形态
    # （零门禁＝先把事排成卡，授权时再收紧）。本分支是 validate_ticket 的第一个判定点：
    # required/allOf/重门一律不到场，「planned 档缺重门字段照样过」由套件正例钉死。
    # 不设「禁带重门字段」：多带无害（计划卡允许携带少量/全部重档字段，零门禁语义不变），
    # 且升格链路正是「最小五面卡 → 就地补齐重档字段（ticket-ops patch 子命令）→ authorize」
    # ——若禁带，补齐后便无法停留在 planned，authorize 也永远拿不到完整本体（S2 实证 (a)）。
    if plan_ticket or five_face_only:
        tier_errs = _planned_tier_errs(body)
        if tier_errs:
            print('ticket-validate: FAIL: planned 档校验未过:', file=sys.stderr)
            for e in tier_errs:
                print(f'  - {e}', file=sys.stderr)
            return 1
        return 0

    # Required fields
    for req in schema.get('required', []):
        if req not in body:
            errs.append(f'缺必填字段: {req}')

    # additionalProperties: false
    if schema.get('additionalProperties') is False:
        allowed = set(schema.get('properties', {}).keys())
        for k in body.keys():
            if k not in allowed and k != 'x-sample':
                errs.append(f'额外字段（schema 禁）: {k}')

    # Properties validation
    props = schema.get('properties', {})

    if 'scope' in body and 'scope' in props:
        scope = body['scope']
        if not isinstance(scope, list):
            errs.append('scope 不是数组')
        else:
            item_rules = props['scope'].get('items', {})
            for i, item in enumerate(scope):
                if not schema_string_valid(item, item_rules):
                    errs.append(f'scope[{i}] 必须是非空字符串')

    # kind enum
    if 'kind' in body and 'kind' in props:
        enum = props['kind'].get('enum', [])
        if enum and body['kind'] not in enum:
            errs.append(f"kind 不在枚举: {body['kind']!r}")
        # new-ticket gate: reject kind=request (retired 2026-10-23)
        if new_ticket and body['kind'] == 'request':
            errs.append(
                "kind=request 已退役（2026-10-23）：新需求一律走任务票（task），"
                "不再创建 request（REQ）；存量 REQ 冻结只读"
            )

    # id pattern
    if 'id' in body and 'id' in props:
        pat = props['id'].get('pattern')
        if pat and not re.fullmatch(pat, body['id']):
            errs.append(f"id 不合 pattern: {body['id']!r}")
        # new-ticket gate: reject REQ-* format (retired 2026-10-23)
        if new_ticket and body['id'].startswith('REQ-'):
            errs.append(
                "REQ-* 格式 id 已退役（2026-10-23）：新需求一律走任务票 <NN>-<slug> 格式；"
                "存量 REQ 冻结只读"
            )

    # complexity enum
    if 'complexity' in body and 'complexity' in props:
        enum = props['complexity'].get('enum', [])
        if enum and body['complexity'] not in enum:
            errs.append(f"complexity 不在枚举: {body['complexity']!r}")

    # profile pattern
    if 'profile' in body and 'profile' in props:
        pat = props['profile'].get('pattern')
        if pat and not re.fullmatch(pat, body['profile']):
            errs.append(f"profile 不合 pattern: {body['profile']!r}")

    # profile_reason shape (storage contract: exactly the seven dimension keys
    # D/B/I/U/S/M/O, each a non-blank string; per-state reason semantics live in
    # references/protocol/complexity-profile.md).  Shape is enforced whenever the
    # field is present (read and open paths alike); presence for new task tickets
    # is enforced further down, gated on new_ticket (legacy tickets have no such
    # field and stay readable — open-time gate vs read-time shape, layered).
    if 'profile_reason' in body and 'profile_reason' in props:
        pr = body['profile_reason']
        pr_rules = props['profile_reason']
        pr_props = pr_rules.get('properties', {})
        if not isinstance(pr, dict):
            errs.append('profile_reason 必须是对象（七维 reason 存储形态：恰七键 D/B/I/U/S/M/O，值＝非空字符串）')
        else:
            for key in pr_rules.get('required', []):
                if key not in pr:
                    errs.append(f'profile_reason 缺维度键: {key}')
            for key in pr:
                if key not in pr_props:
                    errs.append(f'profile_reason 含未知维度键（七维＝D/B/I/U/S/M/O）: {key}')
                elif not schema_string_valid(pr[key], pr_props.get(key, {})):
                    errs.append(f'profile_reason.{key} 必须是非空字符串')

    # user_stories gate (2026-11-04): 新 task 票开票时点必须带至少一条格式合规
    # 的用户故事。presence 只在开票路径（--new-ticket）要求；读取面不要求本字段——
    # 存量票（从未携带）零回扫照常可读（开票校验与读取校验分层，同 profile_reason）。
    # 注意：本字段刻意不进 schema 的 allOf then.required（该清单由本校验器读取面
    # 一并执行，加入会使存量 task 票读取即拒）；开票必备语义由本 new_ticket 门承载。
    if new_ticket and body.get('kind') == 'task' and 'user_stories' not in body:
        errs.append(
            '新 task 票必须提供 user_stories（用户故事数组，至少一条，条目格式 '
            'US<n>: 作为<角色>，我要<功能>，以便<收益>；schema 见 ticket-record.schema.json '
            'user_stories 属性）；存量票读取面不要求本字段'
        )

    # 条目格式单源＝schema user_stories 属性（数组 minItems 1、items pattern
    # ^US<n>: 作为…，我要…，以便…$），本门按 schema 现场执行其在用约束词子集。
    if new_ticket and body.get('kind') == 'task' and 'user_stories' in body:
        us = body['user_stories']
        us_item_rules = props.get('user_stories', {}).get('items', {})
        if not isinstance(us, list):
            errs.append('user_stories 必须是数组（每条＝一个用户故事字符串）')
        elif not us:
            errs.append('user_stories 不能为空数组（kind=task 至少一条用户故事）')
        else:
            for i, item in enumerate(us):
                if not schema_string_valid(item, us_item_rules):
                    errs.append(
                        f'user_stories[{i}] 不合格式（须为 US<n>: 作为<角色>，我要<功能>，以便<收益>）: {item!r}'
                    )

    # ---- 票 329 两段式证据：开票只写意图与边界（AC1）----
    # 语义：新 task 票（非纯记录）开工时点必须给出「要做什么、为什么、怎么做、已定什么」
    # 与「必改/可砍/不做/禁区」，不再要求写死验收命令——验收改为收口按真实 diff 对账
    # （ticket-ops close|flip|flip-index 至 done 调 verify-contract.sh --coverage）。
    # 形状单源＝schema intent/boundaries 属性；本门只做在场与非空判定（与 schema required 同步）。
    # 存量票零回扫：只在 --new-ticket（authorize 升格到 ready）时点生效。
    if new_ticket and body.get('kind') == 'task' and 'record_only' not in body:
        intent_rules = props.get('intent', {})
        intent = body.get('intent')
        if not isinstance(intent, dict):
            errs.append(
                '新 task 票必须提供 intent 节（两段式第一段·意图：goal 目标 / why 缘由 / '
                'design 设计 / decisions 决定；不再要求验收命令），见 ticket-record.schema.json intent 属性'
            )
        else:
            for key in intent_rules.get('required', []):
                value = intent.get(key)
                if isinstance(value, list):
                    if not value or any(not schema_string_valid(item, {'minLength': 1}) for item in value):
                        errs.append(f'intent.{key} 必须是非空字符串数组（每项一条）')
                elif not schema_string_valid(value, intent_rules.get('properties', {}).get(key, {})):
                    errs.append(f'intent 缺意图面或为空: {key}（两段式第一段须写目标/缘由/设计/决定）')
            for key in intent:
                if key not in intent_rules.get('properties', {}):
                    errs.append(f'intent 含未定义字段: {key}（允许 goal/why/design/decisions）')
        boundaries_rules = props.get('boundaries', {})
        boundaries = body.get('boundaries')
        if not isinstance(boundaries, dict):
            errs.append(
                '新 task 票必须提供 boundaries 节（两段式第一段·边界：must_change 必改 / '
                'may_change 可砍 / wont_do 不做 / forbidden 禁区 / budget 预算），见 ticket-record.schema.json boundaries 属性'
            )
        else:
            bd_props = boundaries_rules.get('properties', {})
            # 收口越界门以 must_change|may_change 为唯一允许面：两键只要求在场且为数组，
            # 至少一面非空即可（另一面可为空数组）；两面全空等于「允许改任何东西」，
            # 与 fail-closed 相反。wont_do/forbidden 仍各须非空数组。
            single_face = ('must_change', 'may_change')
            for key in single_face:
                if key not in boundaries:
                    errs.append(f'boundaries 缺边界面或为空: {key}（必改/可砍/不做/禁区）')
                elif not isinstance(boundaries[key], list):
                    errs.append(f'boundaries.{key} 必须是非空字符串数组（每项一条）')
                elif any(not schema_string_valid(item, {'minLength': 1}) for item in boundaries[key]):
                    errs.append(f'boundaries.{key} 必须是非空字符串数组（每项一条）')
            if all(isinstance(boundaries.get(k), list) and not boundaries.get(k) for k in single_face):
                errs.append('boundaries.must_change 与 may_change 至少一面须为非空数组（收口越界门以两者为允许面，二者全空即无边界）')
            for key in boundaries_rules.get('required', []):
                if key in single_face:
                    continue
                value = boundaries.get(key)
                if isinstance(value, list):
                    if not value or any(not schema_string_valid(item, {'minLength': 1}) for item in value):
                        errs.append(f'boundaries.{key} 必须是非空字符串数组（每项一条）')
                elif not schema_string_valid(value, bd_props.get(key, {})):
                    errs.append(f'boundaries 缺边界面或为空: {key}（必改/可砍/不做/禁区）')
            for key in boundaries:
                if key not in bd_props:
                    errs.append(f'boundaries 含未定义字段: {key}（允许 must_change/may_change/wont_do/forbidden/budget）')

    # blocked_by array items pattern
    if 'blocked_by' in body and 'blocked_by' in props:
        if not isinstance(body['blocked_by'], list):
            errs.append('blocked_by 不是数组')
        else:
            items_schema = props['blocked_by'].get('items', {})
            item_pat = items_schema.get('pattern')
            if item_pat:
                for i, item in enumerate(body['blocked_by']):
                    if not isinstance(item, str) or not re.fullmatch(item_pat, item):
                        errs.append(f"blocked_by[{i}] 不合 pattern: {item!r}")

    # 票 329 两段式（AC1/AC6）：开票不再要求结构化 verification——开工只写意图与边界，
    # 验收在收口按真实 diff 对账（evidence.covers）。旧的「改几个文件就要几条验收」等数门
    # 已删：verification 在场时只做形状校验（见下方 verification 逐条判读），不再与 scope 等数，
    # 也不再为旧等数规则保留旁路——没有第二条路径可以让它复活。

    # Seven-dimension profile reason is mandatory for new task tickets at open
    # time (fail-closed); existing tickets never carried this field and are not
    # rescanned — the read path only checks its shape when present (see above).
    if new_ticket and body.get('kind') == 'task' and 'profile_reason' not in body:
        errs.append(
            '新 task 票必须提供 profile_reason（七维逐维 reason 对象：键＝D/B/I/U/S/M/O，'
            '每键非空字符串，存储合同见 ticket-record.schema.json profile_reason 属性与 '
            'references/protocol/complexity-profile.md §2.2）；存量票读取面不要求本字段'
        )

    if 'verification' in body and 'verification' in props:
        ver = body['verification']
        one_of = props['verification'].get('oneOf', [])
        legacy_item_rules = next((
            branch.get('items', {}) for branch in one_of
            if branch.get('type') == 'array' and branch.get('items', {}).get('type') == 'string'
        ), {})
        structured_item_rules = next((
            branch.get('items', {}) for branch in one_of
            if branch.get('type') == 'array' and branch.get('items', {}).get('type') == 'object'
        ), {})
        structured_fields = structured_item_rules.get('properties', {})
        if one_of:
            matched = False
            # Check if matches any of the oneOf schemas
            if isinstance(ver, str):
                matched = any(s.get('type') == 'string' for s in one_of)
            elif isinstance(ver, list):
                matched = any(s.get('type') == 'array' for s in one_of)
            if not matched:
                errs.append('verification 不匹配任何 oneOf schema（须为字符串或数组）')

        if isinstance(ver, list):
            if not ver:
                errs.append('verification 数组不能为空（普通任务至少需要一条谓词）')
            elif all(isinstance(item, str) for item in ver):
                pass
            elif all(isinstance(item, dict) for item in ver):
                pass
            else:
                errs.append('verification 数组不得混用字符串与对象形态')
            for i, predicate in enumerate(ver):
                if isinstance(predicate, str):
                    if not schema_string_valid(predicate, legacy_item_rules):
                        errs.append(f'verification[{i}] 不能为空字符串')
                    continue
                if not isinstance(predicate, dict):
                    errs.append(f'verification[{i}] 必须是非空字符串或对象')
                    continue
                allowed_predicate = {'name', 'description', 'check', 'expect', 'expect_exit', 'fail_msg'}
                for field in predicate:
                    if field not in allowed_predicate:
                        errs.append(f'verification[{i}] 含未定义字段: {field}')
                required = ('name', 'check')
                for field in required:
                    value = predicate.get(field)
                    if not schema_string_valid(value, structured_fields.get(field, {})):
                        errs.append(f'verification[{i}].{field} 必须是非空字符串')
                has_expect = 'expect' in predicate
                has_expect_exit = 'expect_exit' in predicate
                if has_expect == has_expect_exit:
                    errs.append(f'verification[{i}] 必须且只能提供 expect 或 expect_exit 之一')
                if has_expect and not schema_string_valid(predicate['expect'], structured_fields.get('expect', {})):
                    errs.append(f'verification[{i}].expect 必须是非空字符串')
                if has_expect_exit and (not isinstance(predicate['expect_exit'], int) or isinstance(predicate['expect_exit'], bool) or predicate['expect_exit'] < 0):
                    errs.append(f'verification[{i}].expect_exit 必须是非负整数')
                for field in ('description', 'fail_msg'):
                    if field in predicate and not isinstance(predicate[field], str):
                        errs.append(f'verification[{i}].{field} 必须是字符串')

    # Pure record work must opt into the exception explicitly.  This keeps
    # historical tickets readable while preventing new empty-verification
    # records from silently passing a delivery gate.
    if 'record_only' in body:
        record_only = body['record_only']
        if not isinstance(record_only, dict):
            errs.append('record_only 必须是对象')
        elif set(record_only) != {'reason'}:
            errs.append('record_only 仅允许 reason 字段')
        elif not schema_string_valid(record_only.get('reason'), props['record_only']['properties']['reason']):
            errs.append('record_only.reason 必须是非空字符串')
        if body.get('verification') != 'N/A':
            errs.append('record_only 仅允许与 verification="N/A" 配套')
    elif body.get('verification') == 'N/A':
        errs.append('verification="N/A" 必须同时声明 record_only.reason')

    # allOf conditional required (kind=task requires additional fields)
    if 'kind' in body and body['kind'] == 'task':
        all_of = schema.get('allOf', [])
        for rule in all_of:
            if_clause = rule.get('if', {})
            if_props = if_clause.get('properties', {})
            if_kind = if_props.get('kind', {})
            if if_kind.get('const') == 'task':
                then_clause = rule.get('then', {})
                then_required = then_clause.get('required', [])
                for req in then_required:
                    if req not in body:
                        errs.append(f'kind=task 要求字段: {req}')

    if errs:
        print('ticket-validate: FAIL: JSON 不合 schema:', file=sys.stderr)
        for e in errs:
            print(f'  - {e}', file=sys.stderr)
        return 1

    return 0
