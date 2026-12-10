#!/bin/sh
# Input: 会话 id 或 glob 清单（--sessions <id|glob>[,...] 或 --session-id <id>，可重复；glob 支持 * ? [ ]，在已解析会话条目上展开、字典序去重、无命中 exit 2）、可选 --host <auto|dsh|opencode|claude|codex>、可选 --sessions-dir <dir>、可选 --store <path>、可选 --json；或按票聚合模式 --runs <runs-dir>（读 facts/requirements/runs/*.json 的 task 与 usage.tokens_total）；缺省源按 DSH_HOME/sessions/--<cwd 编码>-- 推导（cwd 的 / 全部换 - 并去掉首 - 后两端各包 --）。
# Output: 逐会话与合计的 token 用量统计：--json 输出单行 JSON{schema_version:1,generated_at,status:ok|unavailable,host?,reason?,totals:{calls,input,cache_read,output,peak_input,peak_cache_read,peak_output,peak_total,peak_context,peak_at,peak_context_at},sessions:[{id,host,mode,calls,input,cache_read,output,total,peak_input,peak_cache_read,peak_output,peak_total,peak_context,peak_at,peak_context_at}]}（旧五键语义不变，只增字段；peak_context＝单次调用 input+cache_read+output 最大值，peak_total 旧口径不变）；--runs 模式输出 {schema_version:1,generated_at,status,mode:"runs",tickets:[{ticket,runs,with_usage,without_usage,data_complete,billed_input,peak_billed_input,peak_run,billed_input_basis,records:[{run_id,tokens_total?,usage_source?,sessions?:{main,sub}}],observed_billed_input?,reason?}],totals:{tickets,runs,with_usage,without_usage,data_complete,billed_input,peak_billed_input,observed_billed_input?}}，billed_input＝该票 run record usage.tokens_total 求和、峰值＝单次 run 最大值；任一 run 缺 usage 即 data_complete=false 且该票记 N/A+reason（部分可用观测值另记 observed_billed_input，不计为每票成本）；默认输出人类可读行。源不可用（目录缺失、日志损坏、SQLite 不可读、无匹配会话）→status=unavailable 且 exit 0（fail-open，不伪造数字）；参数错误 exit 2。
# Pos: 包侧多宿主用量计量器（仓侧 rules/implementation/scripts/usage-report.sh 为本件的镜像生成物，由 dev/tools/generate-mirrors.sh 生成，不得手改）：dsh 读 session.v4.jsonl.zstd 的 type=assistant/message data.usage 三键、opencode 读 SQLite message.data.tokens（先复制库与 -wal 到临时目录读副本，源目录零写入）、claude 读 *.jsonl 的 message.usage 并按 message.id 去重（含 sidechain）、codex 读累计快照取最终值并按快照去重；只读宿主存储，零写入、零网络、不输出会话正文。

set -eu

prog=usage-report

usage() {
  cat <<'USAGE'
用法: sh usage-report.sh --sessions <id[,id...]> [--host <h>] [--sessions-dir <dir>] [--store <path>] [--json]
      sh usage-report.sh --session-id <id> [--session-id <id>...] [--host <h>] [--sessions-dir <dir>] [--store <path>] [--json]
参数:
  --sessions <ids|glob> 逗号分隔的会话 id 或 glob 清单（id 形态 [A-Za-z0-9][A-Za-z0-9._-]*；
                       glob 支持 * ? [ ]，含 * ? [ 的项在已解析会话条目上展开（含 bracket
                       字符类），字典序去重，无命中或未闭合 bracket 即 exit 2 指名）
  --session-id <id>    单个会话 id，可重复（与 --sessions 取并集）
  --host <h>           宿主口径：auto（缺省，有存储证据时按证据判定，否则按 dsh 历史口径）｜
                       dsh｜opencode｜claude｜codex
  --sessions-dir <dir> 会话源目录；缺省按 DSH_HOME/sessions/--<cwd 编码>-- 推导
  --store <path>       显式源（opencode 的 SQLite 库文件、claude/codex 的 jsonl 文件或目录）
  --runs <dir>         按票聚合模式：读 <dir>/*.json run record 的 task 与 usage.tokens_total，
                       输出每票 billed_input 与单次峰值；任一 run 缺 usage 即该票 N/A+reason
                       （部分可用观测值记 observed_billed_input，不计为每票成本）。与 --sessions 互斥
  --json               输出单行 JSON（schema_version=1）
  -h / --help          打印本用法
宿主口径:
  dsh       <dir>/<id>/session.v4.jsonl.zstd（zstd -dc 后 type=assistant/message 的 data.usage
            三键 inputTokens/cacheReadTokens/outputTokens 求和，calls＝条数）
  opencode  SQLite 库 message 表 data 列 JSON 的 tokens（input／output／cache.read 求和，
            reasoning 不重复计入；按行 id 去重；缺表/缺列/不可读/无匹配会话即 unavailable）；
            采集先复制库与 -wal 到临时目录读副本，源目录零写入，副本建立失败即 unavailable
            并在 stderr 声明降级（不回落为写源）
  claude    <dir>/<id>.jsonl 或 <dir>/<id>/**/*.jsonl 的 message.usage（input_tokens／
            cache_read_input_tokens／output_tokens；按 message.id 去重，sidechain 记录同命名
            空间计入一次，不漏算不双算）
  codex     同上路径的累计快照 total_token_usage（取最终累计值，同一快照重复上报只计一次；
            只有 last_token_usage 时按逐条求和）
退出码: 0 统计完成或不可用（status=unavailable，fail-open）；2 用法或参数错误
USAGE
}

die2() {
  printf '%s: 错误：%s\n' "$prog" "$*" >&2
  exit 2
}

ids_raw=''
sessions_dir=''
store=''
host=auto
json_out=0
runs_dir=''
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --sessions)
      [ $# -ge 2 ] || die2 '--sessions 缺值'
      ids_raw="${ids_raw}${ids_raw:+,}$2"
      shift 2
      ;;
    --session-id)
      [ $# -ge 2 ] || die2 '--session-id 缺值'
      ids_raw="${ids_raw}${ids_raw:+,}$2"
      shift 2
      ;;
    --sessions-dir)
      [ $# -ge 2 ] || die2 '--sessions-dir 缺值'
      sessions_dir=$2
      shift 2
      ;;
    --store)
      [ $# -ge 2 ] || die2 '--store 缺值'
      store=$2
      shift 2
      ;;
    --runs)
      [ $# -ge 2 ] || die2 '--runs 缺值'
      runs_dir=$2
      shift 2
      ;;
    --host)
      [ $# -ge 2 ] || die2 '--host 缺值'
      host=$2
      shift 2
      ;;
    --json) json_out=1; shift ;;
    *) die2 "未知参数: $1（-h 见用法）" ;;
  esac
done
if [ -n "$runs_dir" ]; then
  [ -z "$ids_raw" ] || die2 '--runs 与 --sessions/--session-id 互斥'
  [ -z "$sessions_dir" ] || die2 '--runs 与 --sessions-dir 互斥'
  [ -z "$store" ] || die2 '--runs 与 --store 互斥'
else
  [ -n "$ids_raw" ] || die2 '缺少 --sessions、--session-id 或 --runs（会话 id 须由派发方显式传入）'
fi
case $host in
  auto|dsh|opencode|claude|codex) ;;
  *) die2 "未知宿主: ${host}（auto|dsh|opencode|claude|codex）" ;;
esac

generated_at=$(date -u '+%Y-%m-%dT%H:%M:%SZ')

if ! command -v python3 >/dev/null 2>&1; then
  if [ "$json_out" -eq 1 ]; then
    printf '{"schema_version":1,"generated_at":"%s","status":"unavailable","reason":"python3 不可用——无法解析会话日志 usage"}\n' \
      "$generated_at"
  else
    printf '%s: 不可用：python3 不可用——无法解析会话日志 usage（status=unavailable，exit 0；fail-open 不伪造数字）\n' "$prog"
  fi
  exit 0
fi

rc=0
python3 - "$generated_at" "$ids_raw" "$sessions_dir" "$store" "$host" "$json_out" "$runs_dir" <<'PY' || rc=$?
import fnmatch
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time

PROG = 'usage-report'
ID_PAT = re.compile(r'^[A-Za-z0-9][A-Za-z0-9._-]*$')
GLOB_CHARS = set('*?[')
SAFE_GLOB = set('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-*?[]')
DB_EXT = ('.db', '.sqlite', '.sqlite3')


class Unavailable(Exception):
    pass


def die2(msg):
    sys.stderr.write('%s: 错误：%s\n' % (PROG, msg))
    sys.stderr.write('%s: 错误：会话参数解析失败（glob／id 形态不符或零命中，详见上方 stderr）\n' % PROG)
    sys.exit(2)


def as_int(value, where):
    if isinstance(value, bool) or not isinstance(value, int) or value < 0:
        raise Unavailable('%s 解析失败（usage 值须为非负整数）' % where)
    return value


def norm_at(value):
    if isinstance(value, bool):
        return None
    if isinstance(value, (int, float)):
        return str(int(value))
    if isinstance(value, str) and value:
        return value
    return None


def resolve_base(store, sessions_dir):
    if store:
        return store
    if sessions_dir:
        return sessions_dir
    dsh_home = os.environ.get('DSH_HOME', '')
    if not dsh_home:
        raise Unavailable('DSH_HOME 未设置且未给 --sessions-dir，无法推导会话目录')
    try:
        cwd = os.getcwd()
    except OSError:
        raise Unavailable('当前目录物理路径不可解析')
    enc = cwd.replace('/', '-')
    if enc.startswith('-'):
        enc = enc[1:]
    return os.path.join(dsh_home, 'sessions', '--%s--' % enc)


def probe_jsonl_kind(path):
    try:
        handle = open(path, 'r', encoding='utf-8', errors='replace')
    except OSError:
        return None
    with handle:
        for idx, line in enumerate(handle):
            if idx >= 200:
                break
            line = line.strip()
            if not line:
                continue
            try:
                rec = json.loads(line)
            except ValueError:
                continue
            if not isinstance(rec, dict):
                continue
            payload = rec.get('payload') if isinstance(rec.get('payload'), dict) else rec
            kind = payload.get('type') or rec.get('type')
            if kind == 'token_count' or 'total_token_usage' in payload or 'total_token_usage' in rec:
                return 'codex'
            if kind == 'assistant' or isinstance(rec.get('message'), dict) or 'isSidechain' in rec:
                return 'claude'
    return None


def detect_host(base, host_req):
    if host_req != 'auto':
        return host_req
    if os.path.isfile(base):
        low = base.lower()
        if low.endswith(DB_EXT):
            return 'opencode'
        if low.endswith('.jsonl'):
            return probe_jsonl_kind(base) or 'dsh'
        return 'dsh'
    if not os.path.isdir(base):
        return 'dsh'
    try:
        names = sorted(os.listdir(base))
    except OSError:
        return 'dsh'
    for name in names:
        if os.path.isfile(os.path.join(base, name, 'session.v4.jsonl.zstd')):
            return 'dsh'
    for root, _dirs, files in os.walk(base):
        for name in sorted(files):
            if name.endswith('.jsonl'):
                kind = probe_jsonl_kind(os.path.join(root, name))
                if kind:
                    return kind
    for name in names:
        if name.lower().endswith(DB_EXT):
            return 'opencode'
    return 'dsh'


def find_db(base):
    if os.path.isfile(base):
        return base
    if not os.path.isdir(base):
        raise Unavailable('opencode 库缺失: %s' % base)
    try:
        names = sorted(os.listdir(base))
    except OSError:
        raise Unavailable('opencode 库不可读: %s' % base)
    if 'opencode.db' in names:
        return os.path.join(base, 'opencode.db')
    for name in names:
        if name.lower().endswith(DB_EXT):
            return os.path.join(base, name)
    raise Unavailable('opencode 库缺失（%s 内无 .db/.sqlite）' % base)


def stat_sig(path):
    sig = []
    for suffix in ('', '-wal'):
        try:
            st = os.stat(path + suffix)
        except OSError:
            sig.append(None)
            continue
        sig.append((st.st_size, st.st_mtime_ns))
    return tuple(sig)


def stage_copy(path):
    # 只读副本：库文件与 -wal 复制到临时目录再读，源目录零写入；
    # 复制期间源持续变化则重试，仍不稳定即显式降级（不回落为写源）。
    tmpdir = None
    try:
        tmpdir = tempfile.mkdtemp(prefix='usage-report-')
        staged = os.path.join(tmpdir, os.path.basename(path))
        for _attempt in range(5):
            before = stat_sig(path)
            shutil.copyfile(path, staged)
            if os.path.exists(staged + '-wal'):
                os.unlink(staged + '-wal')
            if os.path.exists(path + '-wal'):
                shutil.copyfile(path + '-wal', staged + '-wal')
            if stat_sig(path) == before:
                return tmpdir, staged
            time.sleep(0.02)
    except OSError as exc:
        if tmpdir is not None:
            shutil.rmtree(tmpdir, ignore_errors=True)
        raise Unavailable('opencode 库无法建立只读副本: %s（%s）' % (path, type(exc).__name__))
    shutil.rmtree(tmpdir, ignore_errors=True)
    raise Unavailable('opencode 库在建立只读副本期间持续变化: %s' % path)


def open_db(path):
    if not os.path.exists(path):
        raise Unavailable('opencode 库缺失: %s' % path)
    if not os.access(path, os.R_OK):
        raise Unavailable('opencode 库不可读: %s' % path)
    try:
        tmpdir, staged = stage_copy(path)
    except Unavailable as exc:
        sys.stderr.write('%s: 降级：%s（未写源目录）\n' % (PROG, exc))
        raise
    try:
        conn = sqlite3.connect(staged)
        conn.execute('SELECT 1 FROM sqlite_master LIMIT 1').fetchall()
    except sqlite3.Error as exc:
        shutil.rmtree(tmpdir, ignore_errors=True)
        raise Unavailable('opencode SQLite 不可读: %s（%s）' % (path, type(exc).__name__))
    return conn, tmpdir


def db_meta(conn, path):
    try:
        row = conn.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='message'").fetchone()
        if row is None:
            raise Unavailable('opencode 库缺 message 表: %s' % path)
        cols = [r[1] for r in conn.execute('PRAGMA table_info("message")').fetchall()]
    except sqlite3.Error as exc:
        raise Unavailable('opencode SQLite 不可读: %s（%s）' % (path, type(exc).__name__))
    if 'data' not in cols:
        raise Unavailable('opencode message 表缺 data 列: %s' % path)
    sess_col = None
    for cand in ('sessionID', 'session_id', 'sessionId'):
        if cand in cols:
            sess_col = cand
            break
    id_col = 'id' if 'id' in cols else None
    return sess_col, id_col


def db_rows(conn, path, sess_col, id_col):
    names = ['data']
    if sess_col:
        names.append(sess_col)
    if id_col:
        names.append(id_col)
    select = ', '.join('"%s"' % n for n in names)
    try:
        rows = conn.execute('SELECT %s FROM "message"' % select).fetchall()
    except sqlite3.Error as exc:
        raise Unavailable('opencode SQLite 不可读: %s（%s）' % (path, type(exc).__name__))
    return [dict(zip(names, row)) for row in rows]


def db_session_ids(conn, path):
    sess_col, id_col = db_meta(conn, path)
    if sess_col is None:
        raise Unavailable('opencode message 表无可用会话标识列（sessionID/session_id）: %s' % path)
    ids = set()
    for rec in db_rows(conn, path, sess_col, id_col):
        value = rec.get(sess_col)
        if value is not None and ID_PAT.match(str(value)):
            ids.add(str(value))
    return sorted(ids)


def opencode_entries(conn, path, sid):
    sess_col, id_col = db_meta(conn, path)
    entries = []
    seen = set()
    matched = 0
    for rec in db_rows(conn, path, sess_col, id_col):
        raw = rec.get('data')
        if not isinstance(raw, (str, bytes, bytearray)):
            continue
        try:
            data = json.loads(raw)
        except (ValueError, TypeError):
            raise Unavailable('opencode message.data 解析失败: %s' % path)
        if not isinstance(data, dict):
            continue
        if sess_col is not None:
            row_sid = rec.get(sess_col)
        else:
            row_sid = data.get('sessionID', data.get('sessionId', data.get('session_id')))
            if row_sid is None:
                raise Unavailable('opencode message 表无可用会话标识（sessionID/session_id）: %s' % path)
        if str(row_sid) != sid:
            continue
        matched += 1
        tokens = data.get('tokens')
        if not isinstance(tokens, dict):
            continue
        where = 'opencode message.data.tokens'
        inp = as_int(tokens.get('input', 0), where)
        out = as_int(tokens.get('output', 0), where)
        cache = tokens.get('cache')
        if isinstance(cache, dict):
            cache_read = as_int(cache.get('read', 0), where)
        elif cache is None:
            cache_read = as_int(tokens.get('cacheRead', tokens.get('cache_read', 0)), where)
        else:
            raise Unavailable('%s 解析失败（cache 须为对象）' % where)
        if id_col is not None:
            key = rec.get(id_col)
            if key is not None:
                if key in seen:
                    continue
                seen.add(key)
        at = data.get('time')
        if isinstance(at, dict):
            at = at.get('completed', at.get('created'))
        if at is None:
            at = data.get('createdAt', data.get('timestamp'))
        entries.append((inp, cache_read, out, norm_at(at)))
    if matched == 0:
        raise Unavailable('opencode 库无匹配会话: %s' % sid)
    return entries, 'sum'


def dsh_entries(path):
    if not os.path.isfile(path):
        raise Unavailable('会话日志缺失: %s' % path)
    if not os.access(path, os.R_OK):
        raise Unavailable('会话日志不可读: %s' % path)
    if shutil.which('zstd') is None:
        raise Unavailable('zstd 不可用——无法解压 session.v4.jsonl.zstd')
    try:
        proc = subprocess.run(['zstd', '-dc', '--', path], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    except OSError:
        raise Unavailable('zstd 不可用——无法解压 session.v4.jsonl.zstd')
    if proc.returncode != 0:
        raise Unavailable('会话日志解压或解析失败: %s' % path)
    try:
        text = proc.stdout.decode('utf-8')
    except UnicodeDecodeError:
        raise Unavailable('会话日志解压或解析失败: %s' % path)
    entries = []
    for raw in text.splitlines():
        raw = raw.strip()
        if not raw:
            continue
        try:
            rec = json.loads(raw)
        except ValueError:
            raise Unavailable('会话日志解压或解析失败: %s' % path)
        if not isinstance(rec, dict) or rec.get('type') != 'assistant/message':
            continue
        data = rec.get('data')
        usage = data.get('usage') if isinstance(data, dict) else None
        if not isinstance(usage, dict):
            continue
        where = 'dsh data.usage'
        inp = as_int(usage.get('inputTokens', 0), where)
        cache_read = as_int(usage.get('cacheReadTokens', 0), where)
        out = as_int(usage.get('outputTokens', 0), where)
        at = rec.get('timestamp', rec.get('time'))
        if at is None and isinstance(data, dict):
            at = data.get('timestamp', data.get('time'))
        entries.append((inp, cache_read, out, norm_at(at)))
    return entries, 'sum'


def jsonl_paths(base, sid):
    if os.path.isfile(base):
        return [base]
    paths = []
    direct = os.path.join(base, sid + '.jsonl')
    if os.path.isfile(direct):
        paths.append(direct)
    sub = os.path.join(base, sid)
    if os.path.isdir(sub):
        for root, _dirs, files in os.walk(sub):
            for name in sorted(files):
                if name.endswith('.jsonl'):
                    paths.append(os.path.join(root, name))
    return sorted(set(paths))


def claude_entries(paths):
    entries = []
    seen = set()
    for path in paths:
        if not os.access(path, os.R_OK):
            raise Unavailable('会话日志不可读: %s' % path)
        try:
            handle = open(path, 'r', encoding='utf-8')
        except OSError:
            raise Unavailable('会话日志不可读: %s' % path)
        try:
            with handle:
                for raw in handle:
                    raw = raw.strip()
                    if not raw:
                        continue
                    try:
                        rec = json.loads(raw)
                    except ValueError:
                        raise Unavailable('会话日志解压或解析失败: %s' % path)
                    if not isinstance(rec, dict):
                        continue
                    msg = rec.get('message')
                    usage = msg.get('usage') if isinstance(msg, dict) else None
                    if not isinstance(usage, dict):
                        usage = rec.get('usage')
                    if not isinstance(usage, dict):
                        continue
                    key = None
                    if isinstance(msg, dict) and isinstance(msg.get('id'), str):
                        key = msg.get('id')
                    elif isinstance(rec.get('uuid'), str):
                        key = rec.get('uuid')
                    elif isinstance(rec.get('requestId'), str):
                        key = rec.get('requestId')
                    if key is None:
                        raise Unavailable('claude 记录缺去重键（message.id/uuid/requestId）: %s' % path)
                    if key in seen:
                        continue
                    seen.add(key)
                    where = 'claude message.usage'
                    inp = as_int(usage.get('input_tokens', 0), where)
                    cache_read = as_int(usage.get('cache_read_input_tokens',
                                                 usage.get('cache_read_tokens', 0)), where)
                    out = as_int(usage.get('output_tokens', 0), where)
                    at = rec.get('timestamp', rec.get('time'))
                    entries.append((inp, cache_read, out, norm_at(at)))
        except UnicodeDecodeError:
            raise Unavailable('会话日志解压或解析失败: %s' % path)
    return entries, 'sum'


def codex_usage_obj(rec):
    cands = [rec]
    for key in ('payload', 'info', 'data'):
        value = rec.get(key)
        if isinstance(value, dict):
            cands.append(value)
            for key2 in ('info', 'data'):
                inner = value.get(key2)
                if isinstance(inner, dict):
                    cands.append(inner)
    for cand in cands:
        total = cand.get('total_token_usage')
        if isinstance(total, dict):
            return 'cumulative', total
    for cand in cands:
        last = cand.get('last_token_usage')
        if isinstance(last, dict):
            return 'sum', last
    return None, None


def codex_entries(paths):
    cumulative = []
    per_call = []
    seen_cum = set()
    seen_call = set()
    for path in paths:
        if not os.access(path, os.R_OK):
            raise Unavailable('会话日志不可读: %s' % path)
        try:
            handle = open(path, 'r', encoding='utf-8')
        except OSError:
            raise Unavailable('会话日志不可读: %s' % path)
        try:
            with handle:
                for raw in handle:
                    raw = raw.strip()
                    if not raw:
                        continue
                    try:
                        rec = json.loads(raw)
                    except ValueError:
                        raise Unavailable('会话日志解压或解析失败: %s' % path)
                    if not isinstance(rec, dict):
                        continue
                    kind, usage = codex_usage_obj(rec)
                    if usage is None:
                        continue
                    where = 'codex token usage'
                    inp = as_int(usage.get('input_tokens', 0), where)
                    cache_read = as_int(usage.get('cached_input_tokens',
                                                 usage.get('cache_read_input_tokens', 0)), where)
                    out = as_int(usage.get('output_tokens', 0), where)
                    at = norm_at(rec.get('timestamp', rec.get('time')))
                    if kind == 'cumulative':
                        key = (inp, cache_read, out)
                        if key in seen_cum:
                            continue
                        seen_cum.add(key)
                        cumulative.append((inp, cache_read, out, at))
                    else:
                        key = (inp, cache_read, out, at)
                        if key in seen_call:
                            continue
                        seen_call.add(key)
                        per_call.append((inp, cache_read, out, at))
        except UnicodeDecodeError:
            raise Unavailable('会话日志解压或解析失败: %s' % path)
    if cumulative:
        return cumulative, 'cumulative'
    return per_call, 'sum'


def list_ids(host, base, conn, db_path):
    if host == 'opencode':
        return db_session_ids(conn, db_path)
    if not os.path.isdir(base):
        return []
    try:
        names = sorted(os.listdir(base))
    except OSError:
        return []
    ids = set()
    for name in names:
        path = os.path.join(base, name)
        if host == 'dsh':
            if os.path.isdir(path) and ID_PAT.match(name):
                ids.add(name)
            continue
        if name.endswith('.jsonl') and os.path.isfile(path):
            stem = name[:-len('.jsonl')]
            if ID_PAT.match(stem):
                ids.add(stem)
        elif os.path.isdir(path) and ID_PAT.match(name):
            ids.add(name)
    return sorted(ids)


def resolve_ids(ids_raw, host, base, conn, db_path):
    out = []
    seen = set()
    for token in ids_raw.split(','):
        token = token.strip()
        if not token:
            continue
        if not (GLOB_CHARS & set(token)):
            if not ID_PAT.match(token):
                die2('会话 id 形态不合法（须 [A-Za-z0-9][A-Za-z0-9._-]* 或含 *?[ 的 glob）: %s' % token)
            cands = [token]
        else:
            if '/' in token or '..' in token:
                die2('glob 不得含路径分隔或 .. 段: %s' % token)
            if set(token) - SAFE_GLOB:
                die2('glob 字符不合法（仅允许 id 安全字符与 * ? [ ]）: %s' % token)
            if host != 'opencode' and not os.path.isdir(base):
                die2('glob 需目录型会话源（--sessions-dir 或目录型 --store）: %s' % base)
            pool = list_ids(host, base, conn, db_path)
            cands = sorted({cid for cid in pool if fnmatch.fnmatchcase(cid, token)})
            if not cands:
                die2('glob 无命中: %s（会话目录: %s）' % (token, base))
        for cid in cands:
            if cid not in seen:
                seen.add(cid)
                out.append(cid)
    if not out:
        die2('会话 id 清单为空（glob 展开后为空）')
    return out


def aggregate(entries, mode):
    calls = len(entries)
    if not entries:
        return {'calls': 0, 'input': 0, 'cache_read': 0, 'output': 0, 'total': 0,
                'peak_input': 0, 'peak_cache_read': 0, 'peak_output': 0, 'peak_total': 0,
                'peak_context': 0, 'peak_at': None, 'peak_context_at': None}
    if mode == 'cumulative':
        best = max(entries, key=lambda e: (e[0] + e[1] + e[2]))
        tot_in, tot_cache, tot_out = best[0], best[1], best[2]
    else:
        tot_in = sum(e[0] for e in entries)
        tot_cache = sum(e[1] for e in entries)
        tot_out = sum(e[2] for e in entries)
    peak_in = max(e[0] for e in entries)
    peak_cache = max(e[1] for e in entries)
    peak_out = max(e[2] for e in entries)
    peak_entry = max(entries, key=lambda e: (e[0] + e[1] + e[2]))
    return {'calls': calls, 'input': tot_in, 'cache_read': tot_cache, 'output': tot_out,
            'total': tot_in + tot_cache + tot_out,
            'peak_input': peak_in, 'peak_cache_read': peak_cache, 'peak_output': peak_out,
            'peak_total': peak_in + peak_cache + peak_out,
            'peak_context': peak_entry[0] + peak_entry[1] + peak_entry[2],
            'peak_at': peak_entry[3], 'peak_context_at': peak_entry[3]}


def collect(ids_raw, base, host_req):
    host = detect_host(base, host_req)
    conn = None
    tmpdir = None
    db_path = None
    try:
        if host == 'opencode':
            db_path = find_db(base)
            conn, tmpdir = open_db(db_path)
        ids = resolve_ids(ids_raw, host, base, conn, db_path)
        sessions = []
        all_entries = []
        modes = set()
        for sid in ids:
            if host == 'opencode':
                entries, mode = opencode_entries(conn, db_path, sid)
            elif host == 'dsh':
                if not os.path.isdir(base):
                    raise Unavailable('DSH 会话源须为目录（--sessions-dir）: %s' % base)
                entries, mode = dsh_entries(os.path.join(base, sid, 'session.v4.jsonl.zstd'))
            else:
                paths = jsonl_paths(base, sid)
                if not paths:
                    raise Unavailable('会话日志缺失: %s' % (
                        base if os.path.isfile(base) else os.path.join(base, sid + '.jsonl')))
                if host == 'claude':
                    entries, mode = claude_entries(paths)
                else:
                    entries, mode = codex_entries(paths)
            modes.add(mode)
            agg = aggregate(entries, mode)
            row = {'id': sid, 'host': host, 'mode': mode}
            row.update(agg)
            sessions.append(row)
            all_entries.extend(entries)
    finally:
        if conn is not None:
            conn.close()
        if tmpdir is not None:
            shutil.rmtree(tmpdir, ignore_errors=True)
    mode_all = 'cumulative' if modes == {'cumulative'} else 'sum'
    totals = aggregate(all_entries, mode_all)
    return host, sessions, totals


def emit_unavailable(generated_at, reason, host, json_out, mode=None):
    if json_out:
        obj = {'schema_version': 1, 'generated_at': generated_at, 'status': 'unavailable'}
        if mode:
            obj['mode'] = mode
        if host:
            obj['host'] = host
        obj['reason'] = reason
        sys.stdout.write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')) + '\n')
        return
    sys.stdout.write('%s: 不可用：%s（status=unavailable，exit 0；fail-open 不伪造数字）\n'
                     % (PROG, reason))


def emit_ok(generated_at, host, sessions, totals, json_out):
    if json_out:
        obj = {'schema_version': 1, 'generated_at': generated_at, 'status': 'ok', 'host': host,
               'totals': totals, 'sessions': sessions}
        sys.stdout.write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')) + '\n')
        return
    for row in sessions:
        sys.stdout.write('%s: 会话 %s: calls=%d input=%d cache_read=%d output=%d total=%d\n'
                         % (PROG, row['id'], row['calls'], row['input'], row['cache_read'],
                            row['output'], row['total']))
        sys.stdout.write('%s: 会话 %s 峰值（host=%s mode=%s）: peak_total=%d peak_input=%d '
                         'peak_cache_read=%d peak_output=%d peak_at=%s\n'
                         % (PROG, row['id'], row['host'], row['mode'], row['peak_total'],
                            row['peak_input'], row['peak_cache_read'], row['peak_output'],
                            row['peak_at'] if row['peak_at'] is not None else 'N/A'))
    sys.stdout.write('%s: 合计: calls=%d input=%d cache_read=%d output=%d total=%d\n'
                     % (PROG, totals['calls'], totals['input'], totals['cache_read'],
                        totals['output'], totals['total']))
    sys.stdout.write('%s: 峰值合计（host=%s）: peak_total=%d peak_input=%d peak_cache_read=%d '
                     'peak_output=%d peak_at=%s\n'
                     % (PROG, host, totals['peak_total'], totals['peak_input'],
                        totals['peak_cache_read'], totals['peak_output'],
                        totals['peak_at'] if totals['peak_at'] is not None else 'N/A'))


TASK_TICKET_RE = re.compile(r'(?:^|/)facts/requirements/tickets/([0-9]{2,}-[a-z0-9-]+)\.json')


def ticket_from_record(rec):
    task = rec.get('task')
    if isinstance(task, str):
        match = TASK_TICKET_RE.search(task)
        if match:
            return match.group(1)
    ticket = rec.get('ticket')
    if isinstance(ticket, str) and ID_PAT.match(ticket):
        return ticket
    return None


def run_usage_total(rec):
    usage = rec.get('usage')
    if not isinstance(usage, dict):
        return None, None, 'run record 缺 usage'
    total = usage.get('tokens_total')
    if isinstance(total, bool) or not isinstance(total, int) or total < 0:
        return None, None, 'usage.tokens_total 非非负整数'
    source = usage.get('source')
    if not isinstance(source, str):
        source = None
    return total, source, None


def run_sessions(rec):
    sessions = rec.get('sessions')
    if not isinstance(sessions, dict):
        return None
    main = sessions.get('main')
    sub = sessions.get('sub', [])
    if not isinstance(main, str) or not main:
        return None
    if not isinstance(sub, list) or not all(isinstance(item, str) and item for item in sub):
        return None
    return {'main': main, 'sub': sub}


def collect_runs(runs_dir):
    if not os.path.isdir(runs_dir):
        raise Unavailable('runs 目录不存在: %s' % runs_dir)
    try:
        names = sorted(name for name in os.listdir(runs_dir) if name.endswith('.json'))
    except OSError:
        raise Unavailable('runs 目录不可读: %s' % runs_dir)
    groups = {}
    warnings = []
    for name in names:
        path = os.path.join(runs_dir, name)
        if not os.path.isfile(path):
            continue
        try:
            with open(path, encoding='utf-8') as handle:
                rec = json.load(handle)
        except (OSError, ValueError, UnicodeDecodeError):
            warnings.append('run record 不可解析，已跳过: %s' % name)
            continue
        if not isinstance(rec, dict):
            warnings.append('run record 顶层不是对象，已跳过: %s' % name)
            continue
        ticket = ticket_from_record(rec)
        if ticket is None:
            warnings.append('run record 无法归属票，已跳过: %s' % name)
            continue
        group = groups.setdefault(ticket, {
            'ticket': ticket, 'runs': 0, 'with_usage': 0, 'without_usage': 0,
            'total': 0, 'peak': None, 'peak_run': None, 'reasons': [], 'records': []})
        group['runs'] += 1
        total, source, reason = run_usage_total(rec)
        record_row = {
            'run_id': rec.get('run_id') if isinstance(rec.get('run_id'), str) else name[:-len('.json')],
        }
        if total is not None:
            record_row['tokens_total'] = total
            if source is not None:
                record_row['usage_source'] = source
        sessions = run_sessions(rec)
        if sessions is not None:
            record_row['sessions'] = sessions
        group['records'].append(record_row)
        if total is None:
            group['without_usage'] += 1
            group['reasons'].append('%s：%s' % (name, reason))
            continue
        group['with_usage'] += 1
        group['total'] += total
        if group['peak'] is None or total > group['peak']:
            group['peak'] = total
            group['peak_run'] = record_row['run_id']
    tickets = []
    tot_runs = tot_with = tot_without = tot_billed = 0
    tot_peak = None
    for ticket in sorted(groups):
        group = groups[ticket]
        tot_runs += group['runs']
        tot_with += group['with_usage']
        tot_without += group['without_usage']
        row = {
            'ticket': ticket,
            'runs': group['runs'],
            'with_usage': group['with_usage'],
            'without_usage': group['without_usage'],
            'billed_input_basis': 'usage.tokens_total',
            'records': group['records'],
        }
        complete = group['without_usage'] == 0
        row['data_complete'] = complete
        if group['with_usage'] and complete:
            row['billed_input'] = group['total']
            row['peak_billed_input'] = group['peak']
            row['peak_run'] = group['peak_run']
            tot_billed += group['total']
            if tot_peak is None or group['peak'] > tot_peak:
                tot_peak = group['peak']
        else:
            row['billed_input'] = 'N/A'
            row['peak_billed_input'] = 'N/A'
            row['peak_run'] = 'N/A'
            if group['with_usage']:
                row['observed_billed_input'] = group['total']
                tot_billed += group['total']
        if group['without_usage']:
            row['reason'] = '缺 usage 的 run record %d 张（%s）' % (
                group['without_usage'], '；'.join(group['reasons']))
        tickets.append(row)
    complete_all = all(row['data_complete'] for row in tickets)
    totals = {
        'tickets': len(tickets),
        'runs': tot_runs,
        'with_usage': tot_with,
        'without_usage': tot_without,
        'data_complete': complete_all,
        'billed_input': tot_billed if (tot_with and complete_all) else 'N/A',
        'peak_billed_input': tot_peak if (tot_with and complete_all) else 'N/A',
    }
    if not complete_all and tot_with:
        totals['observed_billed_input'] = tot_billed
    return tickets, totals, warnings


def emit_runs(generated_at, runs_dir, json_out):
    try:
        tickets, totals, warnings = collect_runs(runs_dir)
    except Unavailable as exc:
        emit_unavailable(generated_at, str(exc), None, json_out, mode='runs')
        return 0
    if json_out:
        obj = {'schema_version': 1, 'generated_at': generated_at, 'status': 'ok',
               'mode': 'runs', 'tickets': tickets, 'totals': totals}
        if warnings:
            obj['warnings'] = warnings
        sys.stdout.write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')) + '\n')
        return 0
    for row in tickets:
        sys.stdout.write('%s: 票 %s: runs=%d billed_input=%s peak_billed_input=%s peak_run=%s\n'
                         % (PROG, row['ticket'], row['runs'], row['billed_input'],
                            row['peak_billed_input'], row['peak_run']))
        if row.get('reason'):
            sys.stdout.write('%s: 票 %s N/A 原因: %s\n' % (PROG, row['ticket'], row['reason']))
    sys.stdout.write('%s: runs 合计: tickets=%d runs=%d billed_input=%s peak_billed_input=%s\n'
                     % (PROG, totals['tickets'], totals['runs'], totals['billed_input'],
                        totals['peak_billed_input']))
    sys.stdout.write('%s: 口径: billed_input＝run record usage.tokens_total 求和；峰值＝单次 run 最大值\n' % PROG)
    if warnings:
        for warning in warnings:
            sys.stdout.write('%s: 警告：%s\n' % (PROG, warning))
    return 0


def main(argv):
    generated_at, ids_raw, sessions_dir, store, host_req, json_out, runs_dir = argv
    json_out = json_out == '1'
    if runs_dir:
        return emit_runs(generated_at, runs_dir, json_out)
    host = None
    try:
        base = resolve_base(store, sessions_dir)
        if not store and not os.path.isdir(base):
            raise Unavailable('会话目录不存在: %s' % base)
        host = detect_host(base, host_req)
        host, sessions, totals = collect(ids_raw, base, host_req)
    except Unavailable as exc:
        emit_unavailable(generated_at, str(exc), host, json_out)
        return 0
    emit_ok(generated_at, host, sessions, totals, json_out)
    return 0


sys.exit(main(sys.argv[1:8]))
PY
exit "$rc"
