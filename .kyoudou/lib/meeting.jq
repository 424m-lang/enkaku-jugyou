# 共同作業キット: 会議メモ（ラベル「会議メモ」の Issue）を読む道具。kyoudou meeting が、後ろに式を付け足して使う。
# 本文の形は web/src/actions.js の buildMeetingBody と、ボード（board/index.html の parseMeeting）と同じ。
#   見出し: ### 議題 / ### 話したこと / ### 決まったこと / ### 次までにやること
#   やること: - [ ] やること（担当: ユーザー名、期限: 2026-12-20）→ #作業カードの番号
#     会議メモはプロジェクトのリポジトリに共通なので、ほかのリポジトリに出した作業カードは → owner/name#番号

def ismeeting: ([ .labels[]?.name ] | index("会議メモ")) != null;
def mdate: (((.body // "") | capture("<!-- kyoudou:date (?<d>[0-9]{4}-[0-9]{2}-[0-9]{2}) -->")) | .d) // ((.createdAt // "") | .[0:10]);
def mattendees: ((((.body // "") | capture("<!-- kyoudou:attendees (?<v>[^\\n]*?) -->")) | .v) // "")
  | split("|") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0));

# 見出しごとの行（line は 0 から数えた行番号）
def msection($name):
  ((.body // "") | gsub("\r"; "") | split("\n")) as $ls
  | reduce range(0; $ls | length) as $i ({ sec: null, out: [] };
      $ls[$i] as $l
      | if ($l | test("^##+\\s+")) then .sec = ($l | sub("^##+\\s+"; "") | sub("\\s+$"; ""))
        elif ($l | test("^\\s*-{3,}\\s*$")) then .sec = null
        elif .sec == $name and ($l | test("^\\s*[-*]\\s+\\S")) then
          ($l | sub("^\\s*[-*]\\s+"; "")) as $raw
          | if ($raw | gsub("\\s"; "")) == "（なし）" then . else .out += [{ line: $i, raw: $raw }] end
        else . end)
  | .out;

def mparseact:
  .raw as $r
  | (($r | capture("^\\[(?<x>[ xX])\\]\\s+(?<rest>[\\s\\S]*)$")) // { x: " ", rest: $r }) as $a
  | (($a.rest | capture("^(?<t>[\\s\\S]*?)\\s*→\\s*(?<r>[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+)?#(?<c>[0-9]+)\\s*$")) // { t: $a.rest, c: null, r: null }) as $b
  | (($b.t | capture("^(?<t>[\\s\\S]*?)\\s*[（(](?<m>[^（）()]*)[）)]\\s*$")) // null) as $c
  | (if $c != null and ($c.m | test("担当|期限")) then { t: $c.t, m: $c.m } else { t: $b.t, m: "" } end) as $d
  | { line, done: ($a.x != " "), card: $b.c, cardRepo: ($b.r // ""),
      text: ($d.t | gsub("^\\s+|\\s+$"; "")),
      assignee: ((($d.m | capture("担当\\s*[:：]\\s*@?(?<w>[A-Za-z0-9][A-Za-z0-9-]*)")) | .w) // ""),
      due: ((($d.m | capture("期限\\s*[:：]\\s*(?<d>[0-9]{4}-[0-9]{2}-[0-9]{2})")) | .d) // "") };

def macts: [ msection("次までにやること")[] | mparseact ];
def mdecisions: [ msection("決まったこと")[] | .raw | sub("^\\[[ xX]\\]\\s+"; "") ];
def mstrip: (.body // "") | gsub("<!--[\\s\\S]*?-->"; "") | gsub("</?sub>"; "") | gsub("^\\s+|\\s+$"; "") | gsub("\\n{3,}"; "\n\n");

# やることを、番号つきの 1 行にする
def mactline($i):
  "  \($i + 1). " + (if .card then "［作業カード \(.cardRepo)#\(.card)］" elif .done then "［済み］" else "［まだ］" end) + " " + .text
  + (if .assignee != "" then " ／ 担当 @\(.assignee)" else " ／ 担当 未定" end)
  + (if .due != "" then " ／ 期限 \(.due)" else "" end);
