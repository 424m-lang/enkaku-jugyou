# 共同作業キット: 作業範囲の変化と、作業範囲の外の変更（review の続き）
# 入力は作業カード（gh issue view --json body,comments）。
# 先に ME / LEADERS / NUM（カードの番号）/ PRFILES（プルリクエストで変えたファイル）の定義と、common.jq が要る。
# ボード（index.html の scopeInfo）と同じ決まりで調べる。
#   - 作業範囲の外: 予定のファイルのフォルダ（ワイルドカードより前）の中にないファイル
#   - 採用のあとで加わったもの: 採用したときの作業範囲と、いまの作業範囲の違い
#     （採用したとき作業範囲が空だったカードは、作業を始めるときに最初に書いた作業範囲と比べる）

def mk($b; $k): ([ $b | capture("<!-- kyoudou:" + $k + " (?<v>[^\\n]*?) -->") | .v ] | first) // "";
def inscope($plan): (ascii_downcase) as $lf
  | any($plan[]; (fbase) as $x | $x == "" or $lf == $x or ($lf | startswith($x + "/")));
def notin($list): (ascii_downcase) as $v | ($list | map(ascii_downcase) | index($v)) == null;
def jn($xs): if ($xs | length) == 0 then "（なし）" else ($xs[0:8] | join("、")) + (if ($xs | length) > 8 then " ほか \(($xs | length) - 8) 件" else "" end) end;

(.body // "") as $body
| (mk($body; "areas") | splitlist) as $areas
| (mk($body; "files") | splitlist) as $files
| (.comments // []) as $cs
| ([ $cs[] | select((.body // "") | test("kyoudou:decision adopt\\b")) | .createdAt ] | last) as $adoptedAt
| [ $cs[] | select($adoptedAt != null and .createdAt > $adoptedAt)
          | select((.body // "") | contains("kyoudou:prev-files"))
          | { at: .createdAt, by: (.author.login // "?"),
              pa: (mk(.body; "prev-areas") | splitlist), pf: (mk(.body; "prev-files") | splitlist),
              reason: mk(.body; "reason") } ] as $eds0
| ($eds0 | if length > 0 and ((.[0].pa + .[0].pf) | length) == 0 then .[1:] else . end) as $eds
| (if ($eds | length) > 0 then { areas: $eds[0].pa, files: $eds[0].pf } else null end) as $base
| (if $base then [ $areas[] | select(notin($base.areas)) ] else [] end) as $addA
| (if $base then [ $files[] | select(notin($base.files)) ] else [] end) as $addF
| [ $eds[] | select(.reason != "") | "「\(.reason)」（@\(.by)・\(.at[0:10])）" ] as $reasons
| [ PRFILES[] | select(inscope($files) | not) ] as $outside
| "",
  "---- 作業範囲（作業カード #\(NUM)） ----",
  "いまの作業範囲: 画面・機能 \(jn($areas)) ／ ファイル \(jn($files))",
  (if $base == null then empty
   elif ($addA | length) + ($addF | length) == 0 then "採用のあとで、作業範囲は広がっていません。"
   else
     "採用のあとで加わったもの: 画面・機能 \(jn($addA)) ／ ファイル \(jn($addF))",
     "広げた理由: \(if ($reasons | length) > 0 then ($reasons | join(" ／ ")) else "書かれていません" end)"
   end),
  (if ($files | length) == 0 then "作業範囲のファイルが書かれていないため、プルリクエストのファイルはすべて作業範囲の外になります（\($outside | length) 件）。"
   elif ($outside | length) == 0 then "作業範囲の外で変えたファイルはありません。"
   else "作業範囲の外で変えたファイル（\($outside | length) 件）: \(jn($outside))" end),
  "→ リーダーには、ファイル名ではなく、画面・機能の言葉と理由で説明してください。作業範囲の外の変更や、理由の書かれていない広がりがあれば、マージの前に担当者に聞く（notice）よう勧めてください。"
