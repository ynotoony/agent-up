# Input: 票本体 JSON 与复杂度判据（可数判据全部来自票本体；profile .md 参数为接口保留值，不读该件）。
# Output: 复杂度定级与车道建议报文（JSON stdout）与退出码。
# Pos: agent-up/scripts/jv_grade.py——json-validator.py grade 族模块（票 290 拆分；车道建议＝准入下限机械面）。
"""json-validator.py grade 族：票复杂度定级建议＋车道建议（票 290 拆分；非独立入口）.

车道建议＝准入下限的机械面：验收谓词点得出检查名才建议快道，点不出即建议全三阶段。
profile .md 参数为接口保留值（可数判据全部来自票本体，不读该件）。
"""
import json
import re
import sys
from datetime import datetime


def grade_ticket(ticket_path, profile_path):
    """Grade ticket complexity based on criteria.

    Args:
        ticket_path: Path to ticket JSON file
        profile_path: 接口保留参数（complexity-profile.md 路径）：可数判据全部取自
            票本体（scope/forbidden/risks/title），当前实现不读取该文件——与
            ticket-grade.sh 传递面保持接口一致（其脚本头注声明票的七维 profile
            字段不在可算面）

    Returns:
        六元组 (ticket_id, alignment_status, suggested_grade, hits, actual, ticket)：
        hits 为各档命中理由字典、actual 为票本体登记的复杂度值、ticket 为票本体
        （车道建议需读 acceptance/verification 两节）
    """
    try:
        with open(ticket_path, 'r', encoding='utf-8') as f:
            ticket = json.load(f)
    except (IOError, json.JSONDecodeError) as e:
        print(f"ticket-grade: FAIL: 无法读取票: {e}", file=sys.stderr)
        sys.exit(1)

    tid = ticket.get('id', 'unknown')
    actual = ticket.get('complexity', 'N/A')

    # Simplified grading logic (extracted from ticket-grade.sh)
    # Counts various complexity indicators
    hits = {'c3': [], 'c2': [], 'c1': [], 'c0': []}

    # C3 triggers (example: 架构变更、协议设计等)
    scope = ticket.get('scope', [])
    forbidden = ticket.get('forbidden', [])
    risks = ticket.get('risks', [])

    scope_text = ' '.join(scope) if isinstance(scope, list) else str(scope)
    forbidden_text = ' '.join(forbidden) if isinstance(forbidden, list) else str(forbidden)

    # C3: 多层协议、架构重构
    if re.search(r'架构|协议|重构|schema|API.*契约', scope_text + forbidden_text, re.I):
        hits['c3'].append('架构/协议变更')

    # C2: 多文件修改、流程变更
    if len(scope) >= 3 or len(risks) >= 2:
        hits['c2'].append('多文件或多风险点')

    # C1: 单一职责变更
    if len(scope) == 1 or len(scope) == 2:
        hits['c1'].append('单一或双文件变更')

    # C0: 纯记录、格式调整
    title = ticket.get('title', '')
    if re.search(r'登记|记录|格式|typo|文案', title, re.I):
        hits['c0'].append('记录或格式类')

    # Determine suggested grade
    if hits['c3']:
        suggested = 'C3'
    elif hits['c2']:
        suggested = 'C2'
    elif hits['c1']:
        suggested = 'C1'
    else:
        suggested = 'C0'

    alignment = '一致' if suggested == actual else '分歧'

    return (tid, alignment, suggested, hits, actual, ticket)


def _check_head(check):
    """check 命令首段（脚本/程序路径或首个 token；跳过解释器前缀）。"""
    parts = check.strip().split()
    if not parts:
        return ''
    head = parts[0]
    if head.rsplit('/', 1)[-1] in ('sh', 'bash', 'dash', 'zsh', 'python', 'python3'):
        for part in parts[1:]:
            if part.startswith('-'):
                continue
            if '/' in part or part.endswith(('.sh', '.py')):
                return part
    return head


def suggest_lane(ticket, suggested, actual):
    """车道建议（候选，不裁决）：准入下限＝验收谓词点得出检查名。

    复杂度上限取双条件：票面 complexity（actual）与脚本建议（suggested）任一非 C0
    即建议全三阶段。检查名口径＝acceptance[].verify_ref → verification[].name，
    附其 check 首段；语义验收不要求点出检查名，但至少一条机械验收须点得出，
    且每条机械验收都须解析出非空 check，否则建议全三阶段并指名缺项。
    返回字典 lane/reason/bases/missing。
    """
    if suggested != 'C0' or actual != 'C0':
        return {
            'lane': '全三阶段',
            'reason': '非 C0（票面 %s／脚本建议 %s）' % (actual, suggested),
            'bases': [],
            'missing': [],
        }

    acceptance = ticket.get('acceptance')
    if not isinstance(acceptance, list) or not acceptance:
        return {
            'lane': '全三阶段',
            'reason': '验收为空＝无检查名可点',
            'bases': [],
            'missing': [],
        }

    checks = {}
    verification = ticket.get('verification')
    if isinstance(verification, list):
        for entry in verification:
            if isinstance(entry, dict):
                name = entry.get('name')
                if isinstance(name, str) and name:
                    checks[name] = entry.get('check')

    bases = []
    missing = []
    machine_total = 0
    has_non_machine = False
    for index, item in enumerate(acceptance, 1):
        if not isinstance(item, dict):
            has_non_machine = True
            missing.append('验收#%d（非对象）' % index)
            continue
        text = item.get('text') or '验收#%d' % index
        if item.get('kind') != 'machine':
            # 语义/未知 kind：无检查可点，不要求检查名，但也不计入机械证据
            has_non_machine = True
            continue
        machine_total += 1
        ref = item.get('verify_ref')
        check = checks.get(ref) if isinstance(ref, str) else None
        if not (isinstance(check, str) and check.strip()):
            missing.append('%s（verify_ref=%s 未命中带 check 的 verification 条目）'
                           % (text, ref))
            continue
        bases.append((ref, _check_head(check)))

    if missing:
        return {
            'lane': '全三阶段',
            'reason': '存在点不出检查名的验收',
            'bases': [],
            'missing': missing,
        }
    if machine_total == 0:
        return {
            'lane': '全三阶段',
            'reason': '无机械验收＝无检查名可点',
            'bases': [],
            'missing': [],
        }

    lane = '用户即 Review' if has_non_machine else '微任务道'
    return {
        'lane': lane,
        'reason': 'C0 且机械验收点得出检查名',
        'bases': bases,
        'missing': [],
    }


def grade_tickets_batch(ticket_paths, profile_path):
    """Grade multiple tickets and output summary.

    Args:
        ticket_paths: List of ticket JSON paths
        profile_path: 接口保留参数（同上，仅逐票透传；当前实现不读取）

    Returns:
        0 on success
    """
    results = []
    for path in ticket_paths:
        result = grade_ticket(path, profile_path)
        results.append(result)

    # Output per-ticket details
    for tid, alignment, suggested, hits, actual, ticket in results:
        print(f"\n=== 票 {tid} ===")
        print(f"Triage 实际定级: {actual}")
        print(f"脚本建议: {suggested}")
        print(f"对照: {alignment}")

        for level in ['c3', 'c2', 'c1', 'c0']:
            if hits[level]:
                print(f"  {level.upper()} 命中: {', '.join(hits[level])}")

        lane = suggest_lane(ticket, suggested, actual)
        lane_label = lane['lane'] if lane['lane'] == '全三阶段' else lane['lane'] + '（候选）'
        print(f"车道建议: {lane_label}")
        if lane['lane'] == '全三阶段':
            print(f"  缘由: {lane['reason']}")
        for name, head in lane['bases']:
            print(f"  依据检查: {name}｜{head}")
        for item in lane['missing']:
            print(f"  缺检查名: {item}")

    # Summary
    ok = [t for t, a, _, _, _, _ in results if a == '一致']
    div = [(t, s, ac) for t, a, s, _, ac, _ in results if a == '分歧']
    lanes = [(t, suggest_lane(tk, s, ac)['lane']) for t, a, s, _, ac, tk in results]

    print("\n=== 分歧账（脚本建议 vs Triage 实际定级；供采纳票引用） ===")
    print(f"一致: {len(ok)}{('（' + ', '.join(ok) + '）') if ok else ''}")
    print(f"分歧: {len(div)}{('（' + ', '.join(f'{t}→建议{s}（实际{ac}）' for t, s, ac in div) + '）') if div else ''}")
    print("车道建议: " + '；'.join(
        f"{t}→{lane}（候选）" if lane != '全三阶段' else f"{t}→{lane}"
        for t, lane in lanes))
    print(f"评估时点: {datetime.now().strftime('%Y-%m-%d')}｜建议不裁决：分歧以 Triage 为准，机器面仅承载可数判据证据")

    return 0
