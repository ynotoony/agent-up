#!/bin/sh
# Input: --phase <implementation|review|commit>；可选 --repo-root <dir>、--pkg-root <dir>、--profile <json>、--json；读 worker-profile.json 与 context-manifest.txt。
# Output: 单行（或 --json 单行 JSON）worker 启动固定底噪：UTF-8 字符数、固定基线、差值、阈值与 ok|over|unavailable；缺件记 N/A＋reason（exit 0），超阈值 exit 1，用法错误 exit 2。
# Pos: worker 固定底噪测量入口（worker-config 唯一可执行件）；只读零写入，口径与 governance-size 同为 python3 len(UTF-8 文本)。

set -eu
set -f

prog=worker-noise
script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 2

usage() {
  cat <<'USAGE'
用法: sh measure-startup.sh [--phase <implementation|review|commit>] [--repo-root <dir>]
                             [--pkg-root <dir>] [--profile <json>] [--json]
参数:
  --phase <p>      阶段口径（缺省 implementation）；决定角色合同文件
  --repo-root      仓库根（含 AGENTS.md 与 rules/）；缺省按当前 Git 根，其次包根父目录
  --pkg-root       包根（含 SKILL.md）；缺省为本脚本上两级
  --profile        底噪 profile JSON；缺省 <pkg-root>/scripts/worker-config/worker-profile.json
  --json           输出单行 JSON（schema_version=1）
口径: chars＝启动读取集逐件 python3 len(UTF-8 文本) 之和；baseline＝profile 固定基线；
      delta＝baseline−chars（正数＝比基线更小）；threshold＝机械判红上限。
退出码: 0 ok 或 unavailable（N/A＋reason，不伪造数字）；1 chars>threshold；2 用法或环境错误。
USAGE
}

die2() { printf '%s: 错误：%s\n' "$prog" "$*" >&2; exit 2; }

phase=implementation
repo_root=''
pkg_root=''
profile=''
json_out=0
while [ $# -gt 0 ]; do
  case $1 in
    -h|--help) usage; exit 0 ;;
    --phase) [ $# -ge 2 ] || die2 '--phase 缺值'; phase=$2; shift 2 ;;
    --repo-root) [ $# -ge 2 ] || die2 '--repo-root 缺值'; repo_root=$2; shift 2 ;;
    --pkg-root) [ $# -ge 2 ] || die2 '--pkg-root 缺值'; pkg_root=$2; shift 2 ;;
    --profile) [ $# -ge 2 ] || die2 '--profile 缺值'; profile=$2; shift 2 ;;
    --json) json_out=1; shift ;;
    *) die2 "未知参数: $1（-h 见用法）" ;;
  esac
done

case $phase in
  implementation|review|commit) ;;
  *) die2 "phase 不合枚举（implementation|review|commit）: $phase" ;;
esac

[ -n "$pkg_root" ] || pkg_root=$(CDPATH='' cd -- "$script_dir/../.." && pwd) || pkg_root=''
[ -d "$pkg_root" ] || die2 "包根不存在: ${pkg_root:-<空>}"
[ -n "$repo_root" ] || repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || repo_root=''
if [ -z "$repo_root" ]; then
  repo_root=$(CDPATH='' cd -- "$pkg_root/.." && pwd) || die2 '仓库根不可解析（给 --repo-root）'
fi
[ -d "$repo_root" ] || die2 "仓库根不存在: $repo_root"
[ -n "$profile" ] || profile="$pkg_root/scripts/worker-config/worker-profile.json"

command -v python3 >/dev/null 2>&1 || {
  if [ "$json_out" -eq 1 ]; then
    printf '{"schema_version":1,"unit":"utf8_chars","phase":"%s","status":"unavailable","reason":"python3 不可用——无法按 UTF-8 字符计数"}\n' "$phase"
  else
    printf '%s: N/A（python3 不可用——无法按 UTF-8 字符计数）\n' "$prog"
  fi
  exit 0
}

python3 - "$phase" "$repo_root" "$pkg_root" "$profile" "$json_out" <<'PY'
import json
import os
import sys

phase, repo_root, pkg_root, profile_path, json_out = sys.argv[1:6]
json_out = json_out == '1'
prog = 'worker-noise'
manifest_path = os.path.join(pkg_root, 'scripts', 'worker-config', 'context-manifest.txt')


def emit(status, payload):
    if json_out:
        doc = {'schema_version': 1, 'unit': 'utf8_chars', 'phase': phase, 'status': status}
        doc.update(payload)
        sys.stdout.write(json.dumps(doc, ensure_ascii=False, separators=(',', ':')) + '\n')
    else:
        if status == 'unavailable':
            sys.stdout.write('%s: N/A：%s\n' % (prog, payload.get('reason', '启动读取集不可测')))
        else:
            sys.stdout.write('%s: phase=%s chars=%d baseline=%s delta=%s threshold=%s status=%s\n' % (
                prog, phase, payload['chars'], payload['baseline'], payload['delta'],
                payload['threshold'], status))


def unavailable(reason):
    emit('unavailable', {'reason': reason})
    return 0


if not os.path.isfile(profile_path):
    sys.exit(unavailable('底噪 profile 缺失: %s' % profile_path))
try:
    with open(profile_path, encoding='utf-8') as handle:
        profile = json.load(handle)
except (OSError, ValueError):
    sys.exit(unavailable('底噪 profile 不可解析: %s' % profile_path))

threshold = profile.get('threshold_chars')
if isinstance(threshold, bool) or not isinstance(threshold, int) or threshold < 1:
    sys.exit(unavailable('底噪 profile 的 threshold_chars 须为正整数: %s' % profile_path))
baselines = profile.get('baseline_chars')
baseline = None
if isinstance(baselines, dict):
    baseline = baselines.get(phase)
if isinstance(baseline, bool) or not isinstance(baseline, int) or baseline < 0:
    sys.exit(unavailable('底噪 profile 缺 phase=%s 的 baseline_chars' % phase))

if not os.path.isfile(manifest_path):
    sys.exit(unavailable('启动读取集清单缺失: %s' % manifest_path))

files = []
missing = []
try:
    with open(manifest_path, encoding='utf-8') as handle:
        lines = handle.readlines()
except OSError:
    sys.exit(unavailable('启动读取集清单不可读: %s' % manifest_path))

for raw in lines:
    line = raw.strip()
    if not line or line.startswith('#'):
        continue
    if line.startswith('package:'):
        rel = line[len('package:'):]
        path = os.path.join(pkg_root, 'scripts', 'worker-config', rel)
        label = 'package:%s' % rel
    elif line.startswith('repo:'):
        rel = line[len('repo:'):]
        path = os.path.join(repo_root, rel)
        label = 'repo:%s' % rel
    elif line.startswith('role:'):
        rel = line[len('role:'):].replace('{phase}', phase)
        path = os.path.join(repo_root, rel)
        label = 'role:%s' % rel
    else:
        sys.exit(unavailable('启动读取集清单行不合预期: %s' % line))
    try:
        with open(path, encoding='utf-8') as handle:
            text = handle.read()
    except (OSError, UnicodeDecodeError):
        missing.append(label)
        continue
    files.append({'path': label, 'chars': len(text)})

if missing:
    sys.exit(unavailable('启动读取集缺件: %s' % '、'.join(missing)))

chars = sum(item['chars'] for item in files)
status = 'over' if chars > threshold else 'ok'
emit(status, {'chars': chars, 'baseline': baseline, 'threshold': threshold,
              'delta': baseline - chars, 'files': files})
sys.exit(1 if status == 'over' else 0)
PY
