# Input: run record JSON 与 seal/stats 子命令参数（seal 校验并刷新机械字段；stats 聚合 usage 用量数据）。
# Output: 封存后的 run record（seal）或只读用量统计报表（stats）与退出码。
# Pos: agent-up/scripts/jv_run.py——json-validator.py run 族模块。
"""json-validator.py run 族：run record 封存与统计（票 290 拆分；非独立入口）.

seal 校验并刷新机械字段；stats 只读聚合 usage 用量报表。
"""
import json
import os
import re
import sys
import tempfile
from collections import defaultdict


USAGE_KEYS = ('tokens_total', 'requests', 'duration_seconds', 'source', 'at')
USAGE_SOURCES = ('executor', 'coordinator', 'mixed')
USAGE_AT_RE = re.compile(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$')


def _usage_errors(usage):
    """Return schema-shape errors for a usage object (empty list = valid)."""
    errs = []
    if not isinstance(usage, dict):
        return ['usage 不是对象']
    for key in USAGE_KEYS:
        if key not in usage:
            errs.append(f'usage 缺子字段: {key}')
    for key in usage:
        if key not in USAGE_KEYS:
            errs.append(f'usage 含未定义子字段: {key}')
    for key in ('tokens_total', 'requests', 'duration_seconds'):
        if key in usage:
            val = usage[key]
            if isinstance(val, bool) or not isinstance(val, int) or val < 0:
                errs.append(f'usage.{key} 须为 ≥0 整数: {val!r}')
    if 'source' in usage and usage['source'] not in USAGE_SOURCES:
        errs.append(f'usage.source 出枚举 {USAGE_SOURCES}: {usage["source"]!r}')
    if 'at' in usage:
        val = usage['at']
        if not isinstance(val, str) or not USAGE_AT_RE.fullmatch(val):
            errs.append(f'usage.at 不合 pattern YYYY-MM-DDTHH:MM: {val!r}')
    return errs


def seal_run_record(record_path, env_vars):
    """Seal run record with validation and mechanical field updates.

    Args:
        record_path: Path to run record JSON file
        env_vars: Dict with RR_UPDATED_AT, RR_VCS_REF, RR_FP, RR_MF

    Returns:
        0 on success, 1 on validation failure
    """
    try:
        with open(record_path, 'r', encoding='utf-8') as f:
            rec = json.load(f)
    except (IOError, json.JSONDecodeError) as e:
        print(f'run-record: FAIL: seal 校验未过（fail-closed，文件未改动）:', file=sys.stderr)
        print(f'  - JSON 解析失败: {e}', file=sys.stderr)
        return 1

    errs = []

    # Required fields check
    required_top = ['run_id', 'mode', 'phase', 'task', 'status', 'updated_at',
                    'baseline', 'scope', 'last_verified', 'next_step', 'blocker',
                    'modified_files', 'network', 'usage']
    for fld in required_top:
        if fld not in rec:
            errs.append(f'缺顶层必填字段: {fld}')

    # baseline subfields
    if 'baseline' in rec:
        if not isinstance(rec['baseline'], dict):
            errs.append('baseline 不是对象')
        else:
            for sub in ['vcs_ref', 'workspace_fingerprint']:
                if sub not in rec['baseline']:
                    errs.append(f'baseline 缺子字段: {sub}')

    # usage: full five-subfield contract (run-record.sh seal section is authoritative)
    if 'usage' in rec:
        errs.extend(_usage_errors(rec['usage']))

    if errs:
        print('run-record: FAIL: seal 校验未过（fail-closed，文件未改动）:', file=sys.stderr)
        for e in errs:
            print(f'  - {e}', file=sys.stderr)
        return 1

    # Update mechanical fields
    rec['updated_at'] = env_vars['RR_UPDATED_AT']
    rec['baseline']['vcs_ref'] = env_vars['RR_VCS_REF']
    rec['baseline']['workspace_fingerprint'] = env_vars['RR_FP']
    rec['modified_files'] = [ln for ln in env_vars['RR_MF'].split('\n') if ln != '']

    # Atomic write: same-directory temp file + os.replace (crash never leaves half record)
    dirn = os.path.dirname(os.path.abspath(record_path)) or '.'
    tmp = None
    try:
        fd, tmp = tempfile.mkstemp(prefix='.rr-seal.', dir=dirn)
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            json.dump(rec, f, indent=2, ensure_ascii=False)
            f.write('\n')
        os.replace(tmp, record_path)
        tmp = None
    finally:
        if tmp is not None and os.path.exists(tmp):
            os.unlink(tmp)

    print(f'run-record: OK: seal 通过，机械字段已按当前仓库状态刷新（updated_at/vcs_ref/指纹/modified_files）: {record_path}')
    return 0


def stats_run_records(records_dir):
    """Aggregate usage statistics from run records (bad cards fail closed)."""
    if not os.path.isdir(records_dir):
        print(f'run-record: stats: 目录不存在: {records_dir}', file=sys.stderr)
        return 1

    files = sorted([f for f in os.listdir(records_dir) if f.endswith('.json')])
    if not files:
        print('run-record: stats: 无运行记录')
        return 0

    by_task = defaultdict(lambda: {'count': 0, 'phases': set(), 'last': None})
    by_phase = defaultdict(int)
    total = 0
    with_usage = 0
    sums = {'tokens_total': 0, 'requests': 0, 'duration_seconds': 0}
    missing = []

    for fname in files:
        fpath = os.path.join(records_dir, fname)
        try:
            with open(fpath, 'r', encoding='utf-8') as f:
                rec = json.load(f)
        except (IOError, json.JSONDecodeError) as e:
            print(f'run-record: stats: FAIL: 坏 JSON 卡: {fname}（{e}）', file=sys.stderr)
            return 1
        if not isinstance(rec, dict):
            print(f'run-record: stats: FAIL: 卡顶层须为 JSON object: {fname}', file=sys.stderr)
            return 1

        task = rec.get('task', 'unknown')
        phase = rec.get('phase', 'unknown')
        updated = rec.get('updated_at', '')
        by_task[task]['count'] += 1
        by_task[task]['phases'].add(phase)
        by_task[task]['last'] = updated
        by_phase[phase] += 1
        total += 1

        usage = rec.get('usage')
        if usage is None:
            missing.append(str(rec.get('run_id') or fname))
            continue
        errs = _usage_errors(usage)
        if errs:
            print(f'run-record: stats: FAIL: usage 形状坏值: {fname}: ' + '; '.join(errs), file=sys.stderr)
            return 1
        with_usage += 1
        for key in sums:
            sums[key] += usage[key]

    coverage = (100.0 * with_usage / total) if total else 0.0
    print(f'=== 运行记录统计（总计 {total} 条） ===')
    print(f'带 usage 卡: {with_usage}／{total}（覆盖率 {coverage:.0f}%）')
    print(f'tokens_total 合计: {sums["tokens_total"]}')
    print(f'requests 合计: {sums["requests"]}')
    print(f'duration_seconds 合计: {sums["duration_seconds"]}')
    if missing:
        print('缺 usage 卡 run_id:')
        for rid in missing:
            print(f'  {rid}')
    else:
        print('缺 usage 卡 run_id: （无）')
    print('口径: 缺 usage 卡不计入三项合计；坏 JSON/坏 usage 卡 fail-closed 不跳过。')
    print('')

    print('按任务分组:')
    for task in sorted(by_task.keys()):
        info = by_task[task]
        phases_str = ', '.join(sorted(info['phases']))
        print(f"  {task}: {info['count']} 次（{phases_str}）最近 {info['last']}")

    print('\n按阶段分组:')
    for phase in sorted(by_phase.keys()):
        print(f"  {phase}: {by_phase[phase]} 次")

    return 0
