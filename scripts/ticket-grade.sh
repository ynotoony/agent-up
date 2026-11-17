#!/bin/sh
# Input: 一个或多个任务票 JSON 路径（facts/requirements/tickets/*.json 形态，票 70 先例）；判据权威＝
#        agent-up/references/protocol/complexity-profile.md §2.1（C0-C3 可数触发条件）
#        与 §2.3（微任务道承重判据可数面）；车道德协议权威＝rules/assessment.md
#        §6 分级交付道（R-DP-031）；流程权威见 rules/core.md 与 rules/assessment.md / rules/implementation/discipline.md / rules/project.md 三件。票的 profile 七维字段不在可算面，本脚本不读取。
# Output: 每票一节的定级建议表（stdout）——实际定级、脚本建议、对照、各 C 级命中条件清单、
#         车道建议（候选；准入下限＝验收谓词点得出检查名：微任务道／用户即 Review 时逐条
#         打印「依据检查: <verification[].name>｜<check 首段>」，机械验收点不出即建议全
#         三阶段并指名；无机械验收亦落全三阶段）；批量末尾输出分歧账汇总（含逐票车道
#         建议）。建议不裁决：
#         输出只写「建议/候选」，不写「必须/定级为」；车道结论一律「待 Triage 裁决」。
#         `--selftest` 内建正反例与边界夹具自测（临时目录造五张最小票，不读仓内票）。
# Pos: 本仓定级建议器（票 78，判断面最小化第一批，用户 2026-09-22 拍板三选一；票 332 增
#      车道建议与 --selftest）；python3 标准库内嵌（先例 rules/implementation/scripts/run-record.sh
#      seal/stats）；fail-closed——票文件缺失、非 JSON、缺 id/complexity/acceptance/scope
#      字段即报明退出，零副作用（除 --selftest 的临时目录外，全程只读，不写任何文件；
#      不落 __pycache__）。建议与 Triage 定级冲突时以 Triage 为准，分歧如实记录供
#      采纳票引用。

# 用法、判据口径（词表显式登记）与退出码见同目录 README.md 专节。

set -eu
set -f  # 关闭文件名展开：参数只按字面传递

# ---- 路径常量区（票 111 波②建；票 115 波⑤值翻新布局）----
scripts_readme='rules/implementation/scripts/README.md'  # 口径登记面（同目录 README ticket-grade 专节）

usage() {
  cat <<'USAGE'
用法: sh rules/implementation/scripts/ticket-grade.sh <ticket.json> [<ticket.json> ...]
      sh rules/implementation/scripts/ticket-grade.sh --selftest
参数:
  ticket.json  任务票 JSON 路径（至少一个；多个则逐票出节，末尾附分歧账汇总）。
  --selftest   内建正反例与边界夹具自测：临时目录造五张最小票 JSON（不依赖仓内任何票），
               跑同一套车道判断并逐条断言；全过 exit 0，任一不符 exit 1 并指名断言。
               本参数不接受多余实参。
  -h / --help  打印本用法。
输出:
  每票一节：Triage 实际定级｜脚本建议｜对照｜C 级命中条件｜车道建议（候选）与依据检查名
  （快道候选）或点不出检查名的机械验收（全三阶段）。批量末尾：分歧账汇总（一致/分歧计数
  与名单＋逐票车道建议）。--selftest：逐条 PASS/FAIL 判定行。
退出码: 0 全部处理完成（分歧不影响退出码——建议不裁决）；1 fail-closed（票文件缺失、
        非 JSON、缺 id/complexity/acceptance/scope 字段，报明缺项）或 --selftest 断言不符；
        2 用法错误。
USAGE
}

case "${1-}" in
  -h|--help) usage; exit 0 ;;
esac

die() { printf 'ticket-grade: %s\n' "$1" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || \
  die "未找到 python3（判据计算依赖，口径见 $scripts_readme 专节）——无法计算"

# 票 160：使用独立 Python 模块 json-validator.py（grade 模式）
script_dir="$(cd "$(dirname "$0")" && pwd)"
validator_script="${script_dir}/json-validator.py"
[ -f "${validator_script}" ] || die "json-validator.py 不存在: ${validator_script}"

# profile.md 路径（虽然当前实现未使用，但保持接口一致性）
profile_md="${script_dir}/../references/protocol/complexity-profile.md"

# 票 332：--selftest 内建正反例与边界夹具（不读仓内票，避免自证）
run_selftest() {
  st_dir=$(mktemp -d "${TMPDIR:-/tmp}/ticket-grade-selftest.XXXXXX") || {
    printf 'ticket-grade: --selftest: 无法创建临时目录\n' >&2
    return 1
  }
  # shellcheck disable=SC2064  # st_dir 在 trap 安装时已定型
  trap "rm -rf '$st_dir'" EXIT HUP INT TERM
  st_rc=0
  st_total=6

  cat > "${st_dir}/lane-ok.json" <<'JSON'
{
  "id": "selftest-lane-ok",
  "title": "记录：车道建议正例",
  "complexity": "C0",
  "scope": [],
  "acceptance": [
    {"text": "AC1: 演示检查甲", "kind": "machine", "verify_ref": "V-演示甲"},
    {"text": "AC2: 演示检查乙", "kind": "machine", "verify_ref": "V-演示乙"}
  ],
  "verification": [
    {"name": "V-演示甲", "check": "demo-check.sh --alpha", "expect_exit": 0},
    {"name": "V-演示乙", "check": "demo-check.sh --beta", "expect_exit": 0}
  ]
}
JSON

  cat > "${st_dir}/lane-missing.json" <<'JSON'
{
  "id": "selftest-lane-missing",
  "title": "记录：车道建议反例",
  "complexity": "C0",
  "scope": [],
  "acceptance": [
    {"text": "AC1: 缺检查名", "kind": "machine", "verify_ref": "V-不存在"}
  ],
  "verification": [
    {"name": "V-演示甲", "check": "demo-check.sh --alpha", "expect_exit": 0}
  ]
}
JSON

  cat > "${st_dir}/lane-semantic-only.json" <<'JSON'
{
  "id": "selftest-lane-semantic-only",
  "title": "记录：全语义验收",
  "complexity": "C0",
  "scope": [],
  "acceptance": [
    {"text": "AC1: 语义判断", "kind": "semantic"}
  ],
  "verification": [
    {"name": "V-演示甲", "check": "demo-check.sh --alpha", "expect_exit": 0}
  ]
}
JSON

  cat > "${st_dir}/lane-actual-c1.json" <<'JSON'
{
  "id": "selftest-lane-actual-c1",
  "title": "记录：票面 C1",
  "complexity": "C1",
  "scope": [],
  "acceptance": [
    {"text": "AC1: 演示检查甲", "kind": "machine", "verify_ref": "V-演示甲"}
  ],
  "verification": [
    {"name": "V-演示甲", "check": "demo-check.sh --alpha", "expect_exit": 0}
  ]
}
JSON

  cat > "${st_dir}/lane-mixed-manual.json" <<'JSON'
{
  "id": "selftest-lane-mixed-manual",
  "title": "记录：机械加语义",
  "complexity": "C0",
  "scope": [],
  "acceptance": [
    {"text": "AC1: 演示检查甲", "kind": "machine", "verify_ref": "V-演示甲"},
    {"text": "AC2: 语义判断", "kind": "manual", "verify_ref": "V-不存在"}
  ],
  "verification": [
    {"name": "V-演示甲", "check": "demo-check.sh --alpha", "expect_exit": 0}
  ]
}
JSON

  st_result() {  # st_result <n> <label> <out> <期望>...（!前缀＝必须不出现）
    st_i=$1
    st_label=$2
    st_out=$3
    shift 3
    st_ok=1
    for st_pat in "$@"; do
      case $st_pat in
        !*) printf '%s\n' "$st_out" | grep -q -- "${st_pat#!}" && st_ok=0 ;;
        *) printf '%s\n' "$st_out" | grep -q -- "$st_pat" || st_ok=0 ;;
      esac
    done
    if [ "$st_ok" -eq 1 ]; then
      printf -- '--selftest: PASS %s/%s %s\n' "$st_i" "$st_total" "$st_label"
    else
      printf -- 'ticket-grade: --selftest: FAIL %s/%s %s\n' "$st_i" "$st_total" "$st_label" >&2
      st_rc=1
    fi
  }

  st_case() {  # st_case <n> <label> <ticket> <期望>...
    st_i=$1
    st_label=$2
    st_ticket=$3
    shift 3
    if st_out=$(python3 "${validator_script}" grade "${profile_md}" "$st_ticket" 2>&1); then
      st_result "$st_i" "$st_label" "$st_out" "$@"
    else
      printf 'ticket-grade: --selftest: FAIL %s/%s %s（执行失败）\n%s\n' \
        "$st_i" "$st_total" "$st_label" "$st_out" >&2
      st_rc=1
    fi
  }

  st_batch_case() {  # st_batch_case <n> <label> <期望>... —— 批量跑 lane-ok＋lane-actual-c1
    st_i=$1
    st_label=$2
    shift 2
    if st_out=$(python3 "${validator_script}" grade "${profile_md}" \
      "${st_dir}/lane-ok.json" "${st_dir}/lane-actual-c1.json" 2>&1); then
      st_result "$st_i" "$st_label" "$st_out" "$@"
    else
      printf 'ticket-grade: --selftest: FAIL %s/%s %s（执行失败）\n%s\n' \
        "$st_i" "$st_total" "$st_label" "$st_out" >&2
      st_rc=1
    fi
  }

  st_case 1 '正例（C0＋两条 machine 验收）建议 微任务道 并打印依据检查名' \
    "${st_dir}/lane-ok.json" \
    '车道建议: 微任务道（候选）' \
    '依据检查: V-演示甲｜demo-check.sh' \
    '依据检查: V-演示乙｜demo-check.sh'
  st_case 2 '反例（verify_ref 无对应条目）落 全三阶段 并指名缺检查名' \
    "${st_dir}/lane-missing.json" \
    '车道建议: 全三阶段' '缺检查名: AC1: 缺检查名' '!微任务道'
  st_case 3 '全语义验收（无 machine）落 全三阶段 并写无机械验收' \
    "${st_dir}/lane-semantic-only.json" \
    '车道建议: 全三阶段' '缘由: 无机械验收＝无检查名可点' '!微任务道'
  st_case 4 '票面 C1／脚本建议 C0 落 全三阶段（复杂度是上限）' \
    "${st_dir}/lane-actual-c1.json" \
    '车道建议: 全三阶段' '票面 C1／脚本建议 C0' '!微任务道'
  st_case 5 'machine 可解析＋manual 悬空 仍 用户即 Review 并打印 machine 检查名' \
    "${st_dir}/lane-mixed-manual.json" \
    '车道建议: 用户即 Review（候选）' \
    '依据检查: V-演示甲｜demo-check.sh' '!缺检查名:'
  st_batch_case 6 '两票批量汇总行与单票节一致（C0→微任务道，C1→全三阶段）' \
    'selftest-lane-ok→微任务道（候选）' \
    'selftest-lane-actual-c1→全三阶段'

  return "$st_rc"
}

if [ "${1-}" = "--selftest" ]; then
  [ $# -eq 1 ] || {
    printf 'ticket-grade: --selftest 不接受多余参数（收到 %s 个）\n' "$#" >&2
    usage >&2
    exit 2
  }
  run_selftest
  exit $?
fi

[ $# -ge 1 ] || { usage >&2; exit 2; }

exec python3 "${validator_script}" grade "${profile_md}" "$@"
