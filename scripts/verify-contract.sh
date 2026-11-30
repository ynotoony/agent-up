#!/bin/sh
# Input: 验收合同文件（票本体 verification 节的结构化对象数组）；--coverage 模式另读仓库根相对的改动路径清单。
# Output: 覆盖/越界门审计与逐谓词 PASS/FAIL 报文、裁决退出码（0 全过／1 有失败／2 用法或环境错误）。
# Pos: agent-up/scripts/verify-contract.sh——验收谓词执行器（票 329 两段式；JSON 解析唯一引擎＝同目录 json-validator.py）。
# verify-contract.sh - 结构化验收谓词执行器
# 严格校验对象数组字段后，逐条执行 check 并比对 expect 或 expect_exit。
# 普通任务禁止空 verification；纯记录任务必须显式 record_only.reason + verification=N/A。
# 票 329 两段式：新增 --coverage 模式——按真实 diff 对账（covers × boundaries），
#   <changed-files> 为相对仓库根的路径清单（每行一条，通常为 git diff --name-only 输出）：
#   ① 覆盖门：每个改动路径须被 evidence.covers[].paths 的某条命中（前缀匹配），否则拒收并指名文件；
#      evidence.uncovered_justified 可逐条豁免，但必须写明理由，且其覆盖须在场（不是默认放行）；
#      理由必须可查（票 352）：covers 指向的检查正文须出现被豁免文件的路径字面量，搜不到即判红
#      并指名——检查脚本里把路径写成变量会导致字面匹配落空，豁免写法须把路径原样写进 covers 文本；
#   ② 越界门：每个改动路径须落在 boundaries.must_change 或 boundaries.may_change 内（前缀匹配），
#      否则拒收并指名路径与两个允许集合。
#   ③ 未跑不算数：每条被用到的 covers 须带 ran_at（真实执行时间）；缺即拒收。
#   两门均 fail-closed：evidence/boundaries 缺失即拒收（旧形态票走收口门时须先补三节）。
# JSON 解析唯一引擎＝同目录 json-validator.py（票 318：外部 JSON 解释器依赖移除；
# 安装闭包同目录定位，python3 或引擎缺失即 fail-closed 非零退出，不静默降级）。
set -eu

# 用法检查
if [ $# -lt 1 ]; then
  echo "用法: $0 <ticket-file.json>" >&2
  echo "示例: $0 facts/requirements/tickets/<NN>-<slug>.json" >&2
  exit 2
fi

ticket_file="$1"
# 票 329：--coverage <ticket.json> <changed-files> —— 收口按真实 diff 对账（覆盖 + 越界）。
if [ "${1:-}" = "--coverage" ]; then
  if [ $# -ne 3 ]; then
    echo "用法: $0 --coverage <ticket-file.json> <changed-files>" >&2
    exit 2
  fi
  _self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 1
  _engine_cov="${_self_dir}/json-validator.py"
  [ -f "${_engine_cov}" ] || { echo "错误: json-validator.py 不存在（安装闭包缺失）: ${_engine_cov}" >&2; exit 1; }
  command -v python3 >/dev/null 2>&1 || { echo '错误: 需要 python3（覆盖对账依赖）' >&2; exit 1; }
  [ -f "$2" ] || { echo "错误: 票本体不存在: $2" >&2; exit 1; }
  [ -f "$3" ] || { echo "错误: 改动清单不存在: $3" >&2; exit 1; }
  exec python3 - "$2" "$3" <<'PY'
import json
import sys


def under(path, prefixes):
    for pre in prefixes:
        if not isinstance(pre, str):
            continue
        p = pre.rstrip('/')
        if path == p or path.startswith(p + '/'):
            return True
    return False


def main(ticket_path, changed_path):
    try:
        with open(ticket_path, encoding='utf-8') as fh:
            body = json.load(fh)
    except Exception as exc:  # noqa: BLE001
        print(f'错误: 票本体不可读或非合法 JSON: {ticket_path}（{exc}）', file=sys.stderr)
        return 1
    ev = body.get('evidence')
    bd = body.get('boundaries')
    errs = []
    if not isinstance(ev, dict):
        errs.append('缺 evidence 节：收口须按真实改动对账（先补 evidence.covers）')
    if not isinstance(bd, dict):
        errs.append('缺 boundaries 节：收口须核对越界（先补 boundaries.must_change/may_change）')
    if errs:
        for e in errs:
            print(f'coverage: FAIL: {e}', file=sys.stderr)
        return 1

    covers = ev.get('covers') or []
    if not isinstance(covers, list) or not covers:
        errs.append('evidence.covers 为空：未跑不算数')
        covers = []
    # 未跑不算数（AC2）：每条 covers 须同时留 check 原文、真实执行时间 ran_at 与输出位置
    # output——只写命令不算跑过。形状与 ticket-record.schema.json evidence.covers 同源。
    for idx, c in enumerate(covers):
        if not isinstance(c, dict):
            errs.append(f'evidence.covers[{idx}] 须为对象')
            continue
        for key in ('check', 'ran_at', 'output'):
            if not str(c.get(key, '')).strip():
                errs.append(f'evidence.covers[{idx}].{key} 为空：未跑不算数（须留命令原文、真实执行时间与输出位置）')
    # 豁免口不得默认放行（AC2）：uncovered_justified 每条须写明理由，且指明哪条真实跑过的
    # 检查为该路径兜底（covers 指向 evidence.covers[].check）；空理由或空兜底一律拒收。
    just = {}
    for item in (ev.get('uncovered_justified') or []):
        if not isinstance(item, dict) or not str(item.get('path', '')).strip():
            errs.append('uncovered_justified 条目须有非空 path')
            continue
        if not str(item.get('reason', '')).strip():
            errs.append(f"uncovered_justified[{item.get('path')}] 缺理由：显式豁免不得无据")
            continue
        if not str(item.get('covers', '')).strip():
            errs.append(f"uncovered_justified[{item.get('path')}] 缺兜底覆盖（covers 指向真实跑过的检查）：豁免不得默认放行")
            continue
        # 理由可查（票 352 AC1）：豁免理由指向的检查正文必须出现该文件路径字面量。只验
        # 非空会让不属实理由通行（票 347 两次放行、人工复核才发现）；此处按字面实查并
        # 指名文件与 covers 原文。检查脚本内以变量拼出的路径会误红——可核写法＝把路径
        # 原样写进 covers 文本（或改用 evidence.covers[].paths 直接覆盖该文件）。
        _just_path = item['path'].rstrip('/')
        if _just_path not in str(item.get('covers', '')):
            errs.append(
                f"uncovered_justified[{_just_path}] 理由不可核：covers 指向的检查正文未出现该路径字面量"
                f"（covers={str(item.get('covers', '')).strip()}）——把文件路径原样写进检查命令文本，"
                '或改用 evidence.covers 直接覆盖；豁免不因理由文本而在场'
            )
            continue
        just[_just_path] = item['reason']

    try:
        with open(changed_path, encoding='utf-8') as fh:
            changed = [ln.strip() for ln in fh if ln.strip()]
    except Exception as exc:  # noqa: BLE001
        print(f'错误: 改动清单不可读: {changed_path}（{exc}）', file=sys.stderr)
        return 1

    allowed = [x for x in (bd.get('must_change') or [])] + [x for x in (bd.get('may_change') or [])]
    if not allowed:
        errs.append('boundaries.must_change 与 may_change 同时为空：无允许范围，fail-closed')

    for path in changed:
        if allowed and not under(path, allowed):
            errs.append(f'越界: {path}（不在 boundaries.must_change/may_change 内）')
        hit = None
        for c in covers:
            if not isinstance(c, dict):
                continue
            if under(path, c.get('paths') or []):
                hit = c
                break
        # 显式豁免只换「直接命中」，不换「不越界」——越界判定独立于覆盖判定，先于豁免。
        if hit is None:
            if path.rstrip('/') in just or path in just:
                continue
            errs.append(f'缺覆盖: {path}（无 evidence.covers 命中，且未在 uncovered_justified 登记理由与兜底覆盖）')
        elif not str(hit.get('ran_at', '')).strip() or not str(hit.get('output', '')).strip():
            errs.append(f'未跑不算数: 覆盖 {path} 的检查缺 ran_at/output: {hit.get("check", "")}')

    if errs:
        for e in errs:
            print(f'coverage: FAIL: {e}', file=sys.stderr)
        return 1
    print(f'verify-contract: PASS（覆盖/越界对账通过：{len(changed)} 个改动路径，{len(covers)} 条覆盖记录）')
    return 0


if __name__ == '__main__':
    if len(sys.argv) != 3:
        print('用法: coverage-core <ticket.json> <changed-files>', file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1], sys.argv[2]))
PY
fi


if [ ! -f "$ticket_file" ]; then
  echo "错误: 文件不存在 $ticket_file" >&2
  exit 1
fi

# 依赖检查（票 318：外部 JSON 解释器依赖移除，唯一 JSON 引擎 json-validator.py
# 安装闭包定位；与 ticket-ops.sh 同款口径——同目录定位，缺失 fail-closed）
if ! command -v python3 >/dev/null 2>&1; then
  echo "错误: 需要 python3（JSON 引擎 json-validator.py 运行依赖）" >&2
  exit 1
fi
_self_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd) || exit 1
engine="${_self_dir}/json-validator.py"
if [ ! -f "$engine" ]; then
  echo "错误: json-validator.py 不存在（安装闭包缺失）: ${engine}——运行时依赖只认脚本同目录，缺失即安装不到位" >&2
  exit 1
fi

# JSON and record-only metadata are checked without scalar coercion.
top_type=$(python3 "$engine" json type "$ticket_file" '') || top_type=''
if [ "$top_type" != object ]; then
  echo '错误: ticket JSON 顶层必须是 object' >&2
  exit 1
fi

ro_rc=0
ro_reason=$(python3 "$engine" ticket-check record-only "$ticket_file") || ro_rc=$?
case $ro_rc in
  0)
    echo "verify-contract: PASS（纯记录例外：${ro_reason}）"
    exit 0
    ;;
  1)
    echo '错误: record_only 必须恰为含非空字符串 reason 的对象，并与 verification: "N/A" 配套' >&2
    exit 1
    ;;
  3)
    ;;  # 无 record_only：走普通任务校验
  *)
    echo '错误: record_only 判读失败（输入不可读或非合法 JSON；fail-closed）' >&2
    exit 1
    ;;
esac

vv_rc=0
verdict=$(python3 "$engine" ticket-check verification "$ticket_file") || vv_rc=$?
if [ "$vv_rc" -ne 0 ]; then
  echo '错误: verification 结构判读失败（输入不可读或非合法 JSON；fail-closed）' >&2
  exit 1
fi

case $verdict in
  missing|null)
    echo '错误: 普通任务必须提供 verification；纯记录任务须显式 record_only.reason + verification: "N/A"' >&2
    exit 1
    ;;
  string-na)
    echo '错误: verification: "N/A" 必须同时声明 record_only.reason' >&2
    exit 1
    ;;
  string-legacy)
    echo '错误: 存量字符串 verification 不是可执行谓词；不得按 shell 命令执行' >&2
    exit 1
    ;;
  array-empty)
    echo '错误: 普通任务禁止空 verification；纯记录请显式 record_only.reason + verification: N/A' >&2
    exit 1
    ;;
  array-strings-blank)
    echo '错误: legacy verification 字符串数组含非字符串或空白项' >&2
    exit 1
    ;;
  array-strings-legacy)
    echo '错误: legacy verification 字符串数组是散文谓词，不可由此执行器运行' >&2
    exit 1
    ;;
  array-mixed)
    echo '错误: verification 数组不得混用字符串与对象' >&2
    exit 1
    ;;
  boolean|number|object)
    echo "错误: verification 必须是对象数组（当前类型: ${verdict}）" >&2
    exit 1
    ;;
  objects-ok)
    ;;
  objects-bad)
    echo '错误: verification 对象含未知字段、缺失/错误类型字段，或 expect 与 expect_exit 不合约束' >&2
    exit 1
    ;;
  *)
    echo '错误: verification 结构判读失败（引擎裁决不可识别；fail-closed）' >&2
    exit 1
    ;;
esac

verification_count=$(python3 "$engine" json len "$ticket_file" verification)

# 逐条执行验证
all_pass=true
i=0
while [ $i -lt "$verification_count" ]; do
  name=$(python3 "$engine" json get "$ticket_file" "verification.$i.name")
  check=$(python3 "$engine" json get "$ticket_file" "verification.$i.check")
  hee_rc=0
  python3 "$engine" json type "$ticket_file" "verification.$i.expect_exit" >/dev/null 2>&1 || hee_rc=$?
  if [ "$hee_rc" -eq 0 ]; then
    has_expect_exit=true
  else
    has_expect_exit=false
  fi
  expect=$(python3 "$engine" json get "$ticket_file" "verification.$i.expect" '')
  expect_exit=$(python3 "$engine" json get "$ticket_file" "verification.$i.expect_exit" '')

  echo "验证 $((i + 1))/$verification_count: $name"

  # 执行 check 命令（捕获输出与退出码）
  set +e
  actual_output=$(sh -c "$check" 2>&1)
  actual_exit=$?
  set -e

  # 比对 expect_exit（如果有）
  if [ "$has_expect_exit" = true ]; then
    if [ "$actual_exit" -eq "$expect_exit" ]; then
      echo "  PASS"
    else
      echo "  FAIL（期望退出码 ${expect_exit}，实际 ${actual_exit}）"
      all_pass=false
    fi
  # 比对 expect（输出内容）
  elif [ -n "$expect" ]; then
    # 去除引号（引擎输出的字符串已原样，保留 strip 兼容带引号字面量）
    expect_clean=$(echo "$expect" | sed 's/^"\(.*\)"$/\1/')
    # 规范化空白（精确匹配策略）：移除所有空白符（包括换行），适配 JSON 格式输出
    actual_normalized=$(echo "$actual_output" | tr -d ' \t\n\r')
    expect_normalized=$(echo "$expect_clean" | tr -d ' \t\n\r')

    if [ "$actual_normalized" = "$expect_normalized" ]; then
      echo "  PASS"
    else
      # fallback: 尾行匹配（适配 command && echo PASS 格式）
      actual_last_line=$(echo "$actual_output" | tail -1)
      if [ "$actual_last_line" = "$expect_clean" ]; then
        echo "  PASS"
      else
        echo "  FAIL"
        echo "    期望: $expect_clean"
        echo "    实际: $actual_output"
        all_pass=false
      fi
    fi
  else
    # 缺少断言字段
    echo "  FAIL（缺少 expect 或 expect_exit 字段）"
    all_pass=false
  fi

  i=$((i + 1))
done

# 汇总
if [ "$all_pass" = true ]; then
  echo "verify-contract: 全部通过 ($verification_count/$verification_count)"
  exit 0
else
  echo "verify-contract: 存在失败项"
  exit 1
fi
