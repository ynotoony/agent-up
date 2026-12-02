# Input: run record JSON 与 seal/stats 子命令参数（seal 校验并刷新机械字段；stats 按截止日聚合新卡 usage）。
# Output: 封存后的 run record（seal）或只读用量统计报表（stats，含历史卡排除清单）与退出码。
# Pos: agent-up/scripts/jv_run.py——json-validator.py run 族模块。
"""json-validator.py run 族：run record 封存与统计（票 290 拆分；非独立入口）.

seal 校验并刷新机械字段；stats 按截止日只统计新卡，历史卡列清单排除（票 379）。
"""
import json
import os
import re
import sys
import tempfile
from collections import defaultdict
from datetime import date


USAGE_KEYS = ('tokens_total', 'requests', 'duration_seconds', 'source', 'at')
USAGE_SOURCES = ('executor', 'coordinator', 'mixed')
USAGE_AT_RE = re.compile(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$')
# 缺省只统计 2026-12-02 及之后的新卡；--since 可覆盖。
STATS_DEFAULT_SINCE = '2026-12-02'
CALENDAR_DATE_RE = re.compile(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$')
RUN_ID_DATE_RE = re.compile(r'^([0-9]{4})([0-9]{2})([0-9]{2})')
RUN_ID_DATE_TOKEN_RE = re.compile(r'(?:^|[^0-9])([0-9]{4})([0-9]{2})([0-9]{2})(?=[^0-9]|$)')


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


def _parse_calendar_date(text):
    """Return date for YYYY-MM-DD or ISO date-time prefix, else None."""
    if not isinstance(text, str) or len(text) < 10:
        return None
    day = text[:10]
    if CALENDAR_DATE_RE.fullmatch(day) is None:
        return None
    try:
        return date.fromisoformat(day)
    except ValueError:
        return None


def _date_from_identifier(text):
    """Return (date, kind) from a run_id/filename prefix or embedded date token."""
    if not isinstance(text, str):
        return None, ''
    match = RUN_ID_DATE_RE.match(text)
    kind = '日期前缀'
    if match is None:
        match = RUN_ID_DATE_TOKEN_RE.search(text)
        kind = '日期段'
    if match is None:
        return None, ''
    try:
        return date(int(match.group(1)), int(match.group(2)),
                    int(match.group(3))), kind
    except ValueError:
        return None, ''


def _card_effective_date(rec, fname):
    """Card date: updated_at first, then run_id / filename date prefix or token.

    Returns (date, basis) or (None, '') when no usable date is found.
    """
    updated = rec.get('updated_at')
    day = _parse_calendar_date(updated)
    if day is not None:
        return day, f'updated_at {updated}'
    for label, cand in (('run_id', rec.get('run_id')),
                        ('文件名', os.path.splitext(fname)[0])):
        day, kind = _date_from_identifier(cand)
        if day is not None:
            shown = cand[:8] if kind == '日期前缀' else cand
            return day, f'{label} {kind} {shown}'
    return None, ''


def stats_run_records(records_dir, since=None):
    """Aggregate usage statistics from cards on/after the cutoff.

    Cards dated before the cutoff are listed with a reason and never have their
    usage validated (D1=C, 票 379). Bad JSON/usage on counted cards still fails
    closed; an undated card is also fail-closed because it cannot be excluded.
    """
    since_text = STATS_DEFAULT_SINCE if since is None else since
    since_day = _parse_calendar_date(since_text)
    if since_day is None or CALENDAR_DATE_RE.fullmatch(since_text) is None:
        print(f'run-record: stats: 截止日不合口径（YYYY-MM-DD）: {since_text}', file=sys.stderr)
        return 2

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
    excluded = []

    for fname in files:
        fpath = os.path.join(records_dir, fname)
        rec = None
        parse_error = None
        try:
            with open(fpath, 'r', encoding='utf-8') as f:
                rec = json.load(f)
        except (IOError, json.JSONDecodeError) as e:
            parse_error = e

        if parse_error is not None:
            day, basis = _card_effective_date({}, fname)
            if day is not None and day < since_day:
                excluded.append((os.path.splitext(fname)[0],
                                 f'坏 JSON 卡（{basis}）早于截止日 {since_text}'))
                continue
            print(f'run-record: stats: FAIL: 坏 JSON 卡: {fname}（{parse_error}）', file=sys.stderr)
            return 1
        if not isinstance(rec, dict):
            day, basis = _card_effective_date({}, fname)
            if day is not None and day < since_day:
                excluded.append((os.path.splitext(fname)[0],
                                 f'顶层非 JSON object（{basis}）早于截止日 {since_text}'))
                continue
            print(f'run-record: stats: FAIL: 卡顶层须为 JSON object: {fname}', file=sys.stderr)
            return 1

        day, basis = _card_effective_date(rec, fname)
        if day is None:
            print('run-record: stats: FAIL: 无法确定卡日期（updated_at 与 run_id 日期前缀均缺失或非法）: '
                  + fname, file=sys.stderr)
            return 1
        if day < since_day:
            rid = str(rec.get('run_id') or os.path.splitext(fname)[0])
            excluded.append((rid, f'{basis} 早于截止日 {since_text}'))
            continue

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
    print(f'=== 运行记录统计（总计 {total} 条；截止日 {since_text}，仅统计当日及之后） ===')
    if excluded:
        print(f'排除历史卡: {len(excluded)} 条（截止日 {since_text} 之前，不计入统计）')
        for rid, reason in excluded:
            print(f'  {rid}（{reason}）')
    else:
        print(f'排除历史卡: 0 条（截止日 {since_text} 之前）')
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
    print(f'口径: 截止日 {since_text} 之前的历史卡按上列清单排除、不校验 usage；'
          '缺 usage 卡不计入三项合计；坏 JSON/坏 usage 卡 fail-closed 不跳过。')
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
