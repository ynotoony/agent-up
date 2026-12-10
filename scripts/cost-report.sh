#!/bin/sh
# Input: 仓根（位置参数或 --repo-root；缺省当前目录）、可选 --runs <dir>、--tickets <dir>、--session-map <json>、--sessions-dir <dir>、--store <path>、--host <auto|dsh|opencode|claude|codex>、--usage-report <path>、--max-rows <n>、--json；数据源＝同目录 usage-report.sh 的 --runs 与 --sessions 输出（run record 的 usage 与可选 sessions 块）。
# Output: issue #6 四项指标逐票实测与判定（每票 billed input≤3000000、主会话峰值≤80000、子会话≤60、Review 独立），默认人类可读、--json 单行 {schema_version:1,status,mode:"cost-report",overall,thresholds,metrics,tickets,source,warnings}；可测项给 pass/fail，不可测或自报 token 给 N/A+reason（自报 token 只作观测不作门禁）；报告生成即 exit 0（fail-open 不伪造数字），参数或环境错误 exit 2。
# Pos: 成本验收报告入口（成本收口）；复用 usage-report 的 run-record/session 解析，不另造第二套 usage 解析；只读、零网络、零写入；report 可作 issue #6 关闭证据但不翻转票状态。

set -eu

prog=cost-report
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 2

usage() {
  cat <<'USAGE'
用法: sh cost-report.sh [repo-root] [选项]
选项:
  --repo-root <dir>     仓根（缺省当前目录；位置参数等价）
  --runs <dir>          run record 目录（缺省 <repo>/facts/requirements/runs）
  --tickets <dir>       任务票目录（缺省 <repo>/facts/requirements/tickets）
  --session-map <json>  会话树映射文件：{"<票 id>":{"main":"<会话 id> 或 [id...]","sub":[id...]}}
                        与 run record 的 sessions 块合并；缺失即主会话峰值/子会话数 N/A
  --sessions-dir <dir>  宿主会话目录（透传 usage-report）
  --store <path>        宿主存储（透传 usage-report）
  --host <h>            宿主口径 auto|dsh|opencode|claude|codex（透传 usage-report，缺省 auto）
  --usage-report <path> usage-report.sh 路径（缺省同目录）
  --max-rows <n>        人类可读输出每项最多展示行数（缺省 12；--json 不受限）
  --json                输出单行 JSON（schema_version=1）
  -h / --help           打印本用法
判定口径:
  billed input          每票 ≤ 3000000，值＝run record usage.tokens_total 求和（含缓存/输出，
                        非 input-only；usage-report 的 billed_input_basis 同源）
  主会话峰值            每票 ≤ 80000，值＝映射主会话单次调用 input+cache_read+output 最大值
  子会话                每票 ≤ 60，值＝sessions.sub 去重计数
  Review 独立           票面 checkpoint.review 的 reviewer_identity 存在且不等于 head 提交
                        作者（缺实现者身份时以 independent_review 标记为声明依据）
  N/A                  缺 run record/映射/会话源/审查记录，或 usage.source=executor（自报）
退出码: 0 报告已生成（pass/fail/N/A 均如实输出）；2 用法、环境或映射文件错误
USAGE
}

die2() {
  printf '%s: 错误：%s\n' "$prog" "$*" >&2
  exit 2
}

repo_root=''
runs_dir=''
tickets_dir=''
session_map=''
sessions_dir=''
store=''
host=auto
usage_report=''
max_rows=12
json_out=0
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --repo-root) [ $# -ge 2 ] || die2 '--repo-root 缺值'; repo_root=$2; shift 2 ;;
    --runs) [ $# -ge 2 ] || die2 '--runs 缺值'; runs_dir=$2; shift 2 ;;
    --tickets) [ $# -ge 2 ] || die2 '--tickets 缺值'; tickets_dir=$2; shift 2 ;;
    --session-map) [ $# -ge 2 ] || die2 '--session-map 缺值'; session_map=$2; shift 2 ;;
    --sessions-dir) [ $# -ge 2 ] || die2 '--sessions-dir 缺值'; sessions_dir=$2; shift 2 ;;
    --store) [ $# -ge 2 ] || die2 '--store 缺值'; store=$2; shift 2 ;;
    --host) [ $# -ge 2 ] || die2 '--host 缺值'; host=$2; shift 2 ;;
    --usage-report) [ $# -ge 2 ] || die2 '--usage-report 缺值'; usage_report=$2; shift 2 ;;
    --max-rows) [ $# -ge 2 ] || die2 '--max-rows 缺值'; max_rows=$2; shift 2 ;;
    --json) json_out=1; shift ;;
    --*) die2 "未知参数: $1（-h 见用法）" ;;
    *)
      [ -z "$repo_root" ] || die2 "多余位置参数: $1"
      repo_root=$1
      shift
      ;;
  esac
done
case $host in
  auto|dsh|opencode|claude|codex) ;;
  *) die2 "未知宿主: ${host}（auto|dsh|opencode|claude|codex）" ;;
esac
case $max_rows in
  ''|*[!0-9]*) die2 "--max-rows 须为正整数: $max_rows" ;;
esac
[ "$max_rows" -ge 1 ] || die2 "--max-rows 须为正整数: $max_rows"

[ -n "$repo_root" ] || repo_root=$(pwd)
repo_root=$(CDPATH='' cd -- "$repo_root" 2>/dev/null && pwd) || die2 "仓根不存在: ${repo_root}"
[ -n "$runs_dir" ] || runs_dir="$repo_root/facts/requirements/runs"
[ -n "$tickets_dir" ] || tickets_dir="$repo_root/facts/requirements/tickets"
[ -n "$usage_report" ] || usage_report="$script_dir/usage-report.sh"
[ -f "$usage_report" ] || die2 "usage-report.sh 不存在: $usage_report"
if [ -n "$session_map" ] && [ ! -f "$session_map" ]; then
  die2 "session-map 文件不存在: $session_map"
fi
command -v python3 >/dev/null 2>&1 || die2 'python3 不可用——无法聚合成本报告'

t_dir=${TMPDIR:-/tmp}
tmp_runs=''
tmp_plan=''
tmp_sessions=''
tmp_err=''
cleanup() {
  rm -f "$tmp_runs" "$tmp_plan" "$tmp_sessions" "$tmp_err"
}
trap cleanup EXIT HUP INT TERM
tmp_runs=$(mktemp "${t_dir%/}/cost-runs.XXXXXX") || die2 '临时文件创建失败'
tmp_plan=$(mktemp "${t_dir%/}/cost-plan.XXXXXX") || die2 '临时文件创建失败'
tmp_sessions=$(mktemp "${t_dir%/}/cost-sessions.XXXXXX") || die2 '临时文件创建失败'
tmp_err=$(mktemp "${t_dir%/}/cost-err.XXXXXX") || die2 '临时文件创建失败'

urc=0
sh "$usage_report" --runs "$runs_dir" --json > "$tmp_runs" 2> "$tmp_err" || urc=$?
[ "$urc" -eq 0 ] || die2 "usage-report --runs 失败（exit ${urc}）: $(head -c 240 "$tmp_err")"

if ! python3 - "$tmp_runs" "$session_map" > "$tmp_plan" <<'PY'
import json
import re
import sys

runs_path, map_path = sys.argv[1], sys.argv[2]
ID_PAT = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._-]*$')


def fail(message):
    sys.stderr.write('cost-report: 错误：%s\n' % message)
    sys.exit(2)


def load_json(path, label):
    try:
        with open(path, encoding='utf-8') as handle:
            return json.load(handle)
    except (OSError, ValueError, UnicodeDecodeError) as exc:
        fail('%s 不可解析: %s' % (label, exc))


def as_id_list(value, where, required):
    if value is None:
        return []
    if isinstance(value, str):
        value = [value]
    if not isinstance(value, list):
        fail('%s 须为字符串或字符串数组' % where)
    result = []
    for item in value:
        if not isinstance(item, str) or not ID_PAT.match(item):
            fail('%s 含非法会话 id: %r' % (where, item))
        if item not in result:
            result.append(item)
    if required and not result:
        fail('%s 不能为空' % where)
    return result


runs = load_json(runs_path, 'usage-report --runs 输出')
if not isinstance(runs, dict):
    fail('usage-report --runs 输出顶层不是对象')
warnings = runs.get('warnings') if isinstance(runs.get('warnings'), list) else []
source_status = runs.get('status')
source_reason = runs.get('reason')

tickets = {}
for row in runs.get('tickets') or []:
    if not isinstance(row, dict) or not isinstance(row.get('ticket'), str):
        continue
    record_sessions = []
    sources = []
    for record in row.get('records') or []:
        if not isinstance(record, dict):
            continue
        sessions = record.get('sessions')
        if isinstance(sessions, dict) and isinstance(sessions.get('main'), str) and sessions['main']:
            sub = sessions.get('sub') if isinstance(sessions.get('sub'), list) else []
            record_sessions.append({
                'main': [sessions['main']],
                'sub': [item for item in sub if isinstance(item, str) and item],
            })
        if isinstance(record.get('tokens_total'), int):
            sources.append(record.get('usage_source'))
    tickets[row['ticket']] = {
        'ticket': row['ticket'],
        'billed_input': row.get('billed_input'),
        'billed_reason': row.get('reason'),
        'billed_basis': row.get('billed_input_basis'),
        'observed_billed_input': row.get('observed_billed_input'),
        'usage_sources': sources,
        'record_mappings': record_sessions,
    }

mapping = {}
if map_path:
    data = load_json(map_path, 'session-map')
    if not isinstance(data, dict):
        fail('session-map 顶层须为对象')
    for ticket, value in data.items():
        if not isinstance(ticket, str) or not ticket:
            fail('session-map 含空票 id')
        if not isinstance(value, dict):
            fail('session-map[%s] 须为对象' % ticket)
        main = as_id_list(value.get('main'), 'session-map[%s].main' % ticket, True)
        sub = as_id_list(value.get('sub'), 'session-map[%s].sub' % ticket, False)
        mapping[ticket] = {'main': main, 'sub': sub, 'source': 'session-map'}
        if ticket not in tickets:
            tickets[ticket] = {
                'ticket': ticket,
                'billed_input': 'N/A',
                'billed_reason': '无 run record（usage-report --runs 未归属该票）',
                'billed_basis': 'usage.tokens_total',
                'observed_billed_input': None,
                'usage_sources': [],
                'record_mappings': [],
            }

for ticket, info in tickets.items():
    merged = mapping.get(ticket, {'main': [], 'sub': [], 'source': ''})
    mains = list(merged['main'])
    subs = list(merged['sub'])
    sources = [merged['source']] if merged['source'] else []
    for item in info['record_mappings']:
        for sid in item['main']:
            if sid not in mains:
                mains.append(sid)
        for sid in item['sub']:
            if sid not in subs:
                subs.append(sid)
        if item['main'] or item['sub']:
            sources.append('run-record')
    info['main_sessions'] = mains
    info['sub_sessions'] = subs
    info['mapping_present'] = bool(mains or subs)
    info['mapping_source'] = '+'.join(dict.fromkeys(sources)) if sources else ''
    usage_sources = info['usage_sources']
    info['gate_eligible'] = bool(usage_sources) and all(
        source in ('coordinator', 'mixed') for source in usage_sources)
    if any(source == 'executor' for source in usage_sources):
        info['self_reported'] = True
    else:
        info['self_reported'] = False
    if usage_sources and any(source is None for source in usage_sources):
        info['source_unknown'] = True
    else:
        info['source_unknown'] = False

main_ids = sorted({sid for info in tickets.values() for sid in info['main_sessions']})
out = {
    'tickets': [tickets[key] for key in sorted(tickets)],
    'main_ids': main_ids,
    'warnings': warnings,
    'source_status': source_status,
    'source_reason': source_reason,
}
sys.stdout.write(json.dumps(out, ensure_ascii=False, separators=(',', ':')) + '\n')
PY
then
  exit 2
fi

main_ids=$(python3 -c 'import json,sys; print(",".join(json.load(open(sys.argv[1], encoding="utf-8")).get("main_ids", [])))' "$tmp_plan") \
  || die2 '主会话 id 提取失败'

if [ -n "$main_ids" ]; then
  set -- --sessions "$main_ids" --json
  [ -z "$sessions_dir" ] || set -- "$@" --sessions-dir "$sessions_dir"
  [ -z "$store" ] || set -- "$@" --store "$store"
  [ -z "$host" ] || set -- "$@" --host "$host"
  urc=0
  sh "$usage_report" "$@" > "$tmp_sessions" 2> "$tmp_err" || urc=$?
  [ "$urc" -eq 0 ] || die2 "usage-report --sessions 失败（exit ${urc}）: $(head -c 240 "$tmp_err")"
else
  printf '%s\n' '{"status":"skipped","reason":"无映射主会话，未读取会话用量"}' > "$tmp_sessions"
fi

if ! python3 - "$tmp_plan" "$tmp_sessions" "$tickets_dir" "$repo_root" "$json_out" "$max_rows" <<'PY'
import datetime
import json
import os
import re
import subprocess
import sys

plan_path, sessions_path, tickets_dir, repo_root, json_flag, max_rows_raw = sys.argv[1:7]
json_out = json_flag == '1'
max_rows = int(max_rows_raw)

BILLED_LIMIT = 3000000
MAIN_LIMIT = 80000
SUB_LIMIT = 60
SHA_PAT = re.compile(r'^[0-9a-fA-F]{7,40}$')


def load_json(path, label):
    try:
        with open(path, encoding='utf-8') as handle:
            return json.load(handle)
    except (OSError, ValueError, UnicodeDecodeError):
        return None


def metric(verdict, value, reason=None, **extra):
    row = {'verdict': verdict, 'value': value}
    if reason:
        row['reason'] = reason
    row.update(extra)
    return row


def pass_fail(value, limit):
    return 'pass' if value <= limit else 'fail'


plan = load_json(plan_path, 'plan') or {}
session_data = load_json(sessions_path, 'sessions') or {}
session_status = session_data.get('status')
session_reason = session_data.get('reason')
session_rows = {}
if session_status == 'ok':
    for row in session_data.get('sessions') or []:
        if isinstance(row, dict) and isinstance(row.get('id'), str):
            session_rows[row['id']] = row


def review_row(ticket):
    path = os.path.join(tickets_dir, ticket + '.json')
    if not os.path.isfile(path):
        return metric('N/A', 'N/A', '票面不存在: %s' % path)
    data = load_json(path, 'ticket')
    if not isinstance(data, dict):
        return metric('N/A', 'N/A', '票面 JSON 不可解析: %s' % path)
    checkpoint = data.get('checkpoint')
    review = checkpoint.get('review') if isinstance(checkpoint, dict) else None
    if not isinstance(review, dict):
        return metric('N/A', 'N/A', '票面无 checkpoint.review（审查未落盘）')
    reviewer = review.get('reviewer_identity')
    if not isinstance(reviewer, str) or not reviewer.strip():
        return metric('N/A', 'N/A', 'checkpoint.review 缺 reviewer_identity')
    verdict = review.get('verdict')
    head = review.get('head') or review.get('head_sha')
    implementer = None
    if isinstance(head, str) and SHA_PAT.match(head):
        proc = subprocess.run(
            ['git', '-C', repo_root, 'show', '-s', '--format=%ae', head],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        if proc.returncode == 0:
            value = proc.stdout.decode('utf-8', 'replace').strip()
            if value:
                implementer = value
    if implementer is not None:
        if reviewer.strip() == implementer:
            return metric('fail', False, 'reviewer_identity 与 head 提交作者相同（自签不作独立审查）',
                          reviewer=reviewer, implementer=implementer, review_verdict=verdict)
        return metric('pass', True, None, reviewer=reviewer, implementer=implementer,
                      review_verdict=verdict, basis='reviewer≠head-author')
    independent = review.get('independent_review')
    if isinstance(independent, bool):
        declared = independent
    elif isinstance(independent, str):
        declared = independent.strip().lower() not in ('', 'false', 'no', 'none', 'n/a')
    else:
        declared = False
    if declared:
        return metric('pass', True, None, reviewer=reviewer, implementer='N/A',
                      review_verdict=verdict, basis='independent_review 标记（实现者身份不可得）')
    return metric('N/A', 'N/A', '实现者身份不可得且无 independent_review 标记，独立性不可证',
                  reviewer=reviewer, review_verdict=verdict)


rows = []
for info in plan.get('tickets') or []:
    ticket = info['ticket']
    # 每票 billed input
    billed_value = info.get('billed_input')
    if isinstance(billed_value, bool) or not isinstance(billed_value, int):
        billed = metric('N/A', 'N/A', info.get('billed_reason') or 'usage-report --runs 未给出 billed_input')
        if isinstance(info.get('observed_billed_input'), int):
            billed['observed_billed_input'] = info['observed_billed_input']
    elif info.get('self_reported'):
        billed = metric('N/A', 'N/A', 'usage.source=executor（执行体自报），只作观测不作门禁',
                        observed_billed_input=billed_value)
    elif info.get('source_unknown'):
        billed = metric('N/A', 'N/A', 'usage.source 缺失，无法证明非自报，只作观测',
                        observed_billed_input=billed_value)
    else:
        billed = metric(pass_fail(billed_value, BILLED_LIMIT), billed_value,
                        basis=info.get('billed_basis') or 'usage.tokens_total')

    # 主会话峰值
    mains = info.get('main_sessions') or []
    if not info.get('mapping_present') or not mains:
        main_peak = metric('N/A', 'N/A',
                           'run record/session-map 未登记主会话映射（sessions.main）')
    elif session_status != 'ok':
        main_peak = metric('N/A', 'N/A', '会话源不可用: %s' % (session_reason or session_status or 'unknown'))
    else:
        peaks = []
        missing = []
        for sid in mains:
            row = session_rows.get(sid)
            if row is None or not isinstance(row.get('peak_context'), int):
                missing.append(sid)
                continue
            peaks.append((row['peak_context'], sid))
        if missing:
            main_peak = metric('N/A', 'N/A', '映射会话不可读或缺少 peak_context: %s' % ','.join(missing))
        else:
            peak, peak_sid = max(peaks)
            main_peak = metric(pass_fail(peak, MAIN_LIMIT), peak,
                               sessions=mains, peak_session=peak_sid,
                               basis='单次调用 input+cache_read+output 最大值')

    # 子会话次数
    subs = info.get('sub_sessions') or []
    if not info.get('mapping_present'):
        sub_sessions = metric('N/A', 'N/A',
                              'run record/session-map 未登记子会话映射（sessions.sub）')
    else:
        sub_sessions = metric(pass_fail(len(subs), SUB_LIMIT), len(subs),
                              sessions=subs, basis='sessions.sub 去重计数')

    rows.append({
        'ticket': ticket,
        'billed_input': billed,
        'main_peak': main_peak,
        'sub_sessions': sub_sessions,
        'review_independent': review_row(ticket),
        'mapping_source': info.get('mapping_source') or 'N/A',
    })


def summarize(key):
    verdicts = [row[key]['verdict'] for row in rows]
    failed = verdicts.count('fail')
    passed = verdicts.count('pass')
    na = verdicts.count('N/A')
    if failed:
        verdict = 'fail'
    elif passed and na == 0:
        verdict = 'pass'
    elif passed:
        verdict = 'incomplete'
    else:
        verdict = 'N/A'
    return {'verdict': verdict, 'passed': passed, 'failed': failed, 'na': na, 'tickets': len(verdicts)}


metrics = {
    'ticket_billed_input': dict(summarize('billed_input'), threshold=BILLED_LIMIT, unit='tokens'),
    'main_session_peak': dict(summarize('main_peak'), threshold=MAIN_LIMIT, unit='tokens'),
    'sub_sessions': dict(summarize('sub_sessions'), threshold=SUB_LIMIT, unit='sessions'),
    'review_independent': dict(summarize('review_independent'), threshold='independent', unit='boolean'),
}
order = ['ticket_billed_input', 'main_session_peak', 'sub_sessions', 'review_independent']
statuses = [metrics[key]['verdict'] for key in order]
if 'fail' in statuses:
    overall = 'fail'
elif all(status == 'pass' for status in statuses):
    overall = 'pass'
elif any(status in ('pass', 'incomplete', 'fail') for status in statuses):
    overall = 'incomplete'
else:
    overall = 'N/A'

warnings = list(plan.get('warnings') or [])
if plan.get('source_status') == 'unavailable':
    warnings.append('usage-report --runs 不可用: %s' % (plan.get('source_reason') or 'unknown'))
if session_status == 'unavailable':
    warnings.append('usage-report --sessions 不可用: %s' % (session_reason or 'unknown'))

report = {
    'schema_version': 1,
    'generated_at': datetime.datetime.utcnow().strftime('%Y-%m-%dT%H:%M:%SZ'),
    'status': 'ok',
    'mode': 'cost-report',
    'issue': 'https://github.com/ynotoony/agent-up/issues/6',
    'overall': overall,
    'thresholds': {
        'ticket_billed_input': BILLED_LIMIT,
        'main_session_peak': MAIN_LIMIT,
        'sub_sessions': SUB_LIMIT,
        'review_independent': True,
    },
    'metrics': metrics,
    'tickets': rows,
    'source': {
        'runs': plan.get('source_status'),
        'sessions': session_status,
        'main_sessions': len(plan.get('main_ids') or []),
    },
    'warnings': warnings,
}

if json_out:
    sys.stdout.write(json.dumps(report, ensure_ascii=False, separators=(',', ':')) + '\n')
    sys.exit(0)

labels = {
    'ticket_billed_input': '每票 billed input ≤ %d' % BILLED_LIMIT,
    'main_session_peak': '主会话峰值 ≤ %d' % MAIN_LIMIT,
    'sub_sessions': '子会话 ≤ %d' % SUB_LIMIT,
    'review_independent': 'Review 独立',
}
values = {

    'ticket_billed_input': lambda row: row['billed_input'],
    'main_session_peak': lambda row: row['main_peak'],
    'sub_sessions': lambda row: row['sub_sessions'],
    'review_independent': lambda row: row['review_independent'],
}
prints = []


def emit(line=''):
    prints.append(line)


emit('cost-report: issue #6 成本验收（%s）' % report['generated_at'])
emit('cost-report: 口径 billed_input=run record usage.tokens_total（含缓存/输出，非 input-only）；主会话峰值=单次调用 input+cache_read+output 最大值；自报 token 只作观测')
for key in order:
    summary = metrics[key]
    verdicts = [values[key](row)['verdict'] for row in rows]
    failed = verdicts.count('fail')
    passed = verdicts.count('pass')
    na = verdicts.count('N/A')
    emit('cost-report: %s: %s（pass=%d fail=%d N/A=%d）'
         % (labels[key], summary['verdict'], passed, failed, na))
    shown = 0
    for row in rows:
        if shown >= max_rows:
            break
        item = values[key](row)
        if item['verdict'] == 'N/A':
            reason = item.get('reason') or 'N/A'
            if len(reason) > 120:
                reason = reason[:117] + '...'
            emit('cost-report:   - %s: N/A — %s' % (row['ticket'], reason))
        elif key == 'review_independent':
            emit('cost-report:   - %s: %s（reviewer=%s implementer=%s verdict=%s）'
                 % (row['ticket'], item['verdict'], item.get('reviewer', 'N/A'),
                    item.get('implementer', 'N/A'), item.get('review_verdict', 'N/A')))
        else:
            emit('cost-report:   - %s: %s（%s）' % (row['ticket'], item['value'], item['verdict']))
        shown += 1
    if len(rows) > shown:
        emit('cost-report:   - …另有 %d 票，见 --json' % (len(rows) - shown))
emit('cost-report: 结论: %s（指标 pass=%d fail=%d incomplete/N-A=%d）'
     % (overall,
        sum(1 for key in order if metrics[key]['verdict'] == 'pass'),
        sum(1 for key in order if metrics[key]['verdict'] == 'fail'),
        sum(1 for key in order if metrics[key]['verdict'] not in ('pass', 'fail'))))
if not rows:
    emit('cost-report: 无可用票据：usage-report --runs 未归属任何 run record（详见 warnings）')
for warning in warnings[:5]:
    emit('cost-report: 警告: %s' % warning)
if len(warnings) > 5:
    emit('cost-report: 警告: …另有 %d 条，见 --json' % (len(warnings) - 5))
sys.stdout.write('\n'.join(prints) + '\n')
PY
then
  exit 2
fi
