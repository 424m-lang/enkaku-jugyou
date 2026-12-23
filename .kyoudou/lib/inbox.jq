# 共同作業キット: お知らせ箱（前回の確認から増えた「自分に関係すること」だけを出す）
# kyoudou が、先頭に ME / LEADERS / CUR / SINCE / SEEN / MAINB の定義と common.jq を付け足す。
# 出力の 1 行目は「KEYS:」で始まる、今回伝えたお知らせの目印（次から同じものを出さないため）。2 行目からが本文。

def ownerof: (([ .assignees.nodes[]?.login ] | first) // .author.login // "?");
def inlist($l; $x): ($l | index($x)) != null;
def by: (.author.login // "?");

# 作業カードを、重なりを調べやすい形にする（$prs = 開いているプルリクエスト）
def cardof($prs): . as $i
  | (marker("areas") | splitlist) as $areas
  | (marker("files") | splitlist) as $planned
  | { number, title, state: (.state // "OPEN"), createdAt, owner: ownerof,
      areas: $areas, planned: $planned,
      files: (($planned + [ $prs[] | select(.card == $i.number) | .files[] ]) | unique),
      comments: [ .comments.nodes[]? ] };

def kindof: (.body // "") as $b
  | if ($b | contains("kyoudou:notice")) then "notice"
    elif ($b | contains("kyoudou:by-meeting")) then "update"
    elif ($b | contains("kyoudou:decision")) then "decision"
    elif ($b | contains("kyoudou:log")) then "log"
    elif ($b | contains("kyoudou:edit")) then "edit"
    elif ($b | contains("kyoudou:update")) then "update"
    else "comment" end;

def decisiontext: ((.body // "") | capture("kyoudou:decision (?<a>[a-z-]+)(?: (?<n>[0-9]+))?") // { a: "", n: null }) as $m
  | if $m.a == "adopt" then "採用"
    elif $m.a == "hold" then "保留"
    elif $m.a == "decline" then "見送り"
    elif $m.a == "combine" then "#\($m.n) に統合"
    elif $m.a == "combine-from" then "#\($m.n) の案をこのカードに統合"
    else "判断" end;

# 本文の中に @ユーザー名 があるか（GitHub のユーザー名は英数字とハイフン）
def mentions($l): (.body // "") | ascii_downcase | test("@" + ($l | ascii_downcase) + "([^a-z0-9-]|$)");
def withgist: gist as $g | if $g == "" then "" else ": " + $g end;

.data.repository as $r
| [ ($r.open.nodes // [])[]
    | { number, title, mergeable, author: by,
        card: ([ (.headRefName | capture("^card-(?<n>[0-9]+)") | .n | tonumber) ] + [ .closingIssuesReferences.nodes[]?.number ] | first),
        files: [ (.files.nodes // [])[] | .path ] } ] as $prs
| ([ ($r.active.nodes // [])[], (if $r.cur then $r.cur else empty end) ]
   | unique_by(.number) | map(cardof($prs))
   | map(select(.state == "OPEN" and (.owner == ME or .number == CUR)))) as $mine
| ($mine | map(.number)) as $mynums
| [ ($r.recent.nodes // [])[] | cardof($prs) ] as $recent
| (
    # 1. 新しい作業カードが、自分の作業カードと重なっている
    [ $recent[] | select(.state == "OPEN" and .createdAt > SINCE and .owner != ME and (inlist($mynums; .number) | not)) as $c
      | $mine[] as $m | overlap($m; $c)
      | { key: "new-\($c.number)-\($m.number)", at: $c.createdAt,
          text: "🆕 \(who($c.owner)) が新しい作業カード #\($c.number)「\($c.title)」を出しました。あなたの #\($m.number)「\($m.title)」と作業範囲が重なっている可能性があります: \(pairtext)" } ]

    # 2. ほかの作業カードの作業範囲が変わって、自分の作業カードと重なった
  + [ $recent[] | select(.state == "OPEN" and .owner != ME and (inlist($mynums; .number) | not)) as $c
      | ([ $c.comments[] | select(kindof == "edit" and .createdAt > SINCE and by != ME) ] | last) as $e
      | select($e != null)
      | $mine[] as $m | overlap($m; $c)
      | { key: "edit-\($c.number)-\($m.number)-\($e.createdAt)", at: $e.createdAt,
          text: "✏️ 作業カード #\($c.number)「\($c.title)」（担当 \(who($c.owner))）の作業範囲が変わり、あなたの #\($m.number)「\($m.title)」と重なっている可能性があります: \(pairtext)" } ]

    # 3. 自分の作業カードへの、ほかの人からの書き込み
  + [ $recent[] | select(inlist($mynums; .number)) as $c
      | $c.comments[] | select(.createdAt > SINCE and by != ME) | kindof as $k | select($k != "update")
      | { key: "cm-\($c.number)-\(.createdAt)-\(by)", at: .createdAt,
          text: (if $k == "decision" then "🧭 リーダー \(who(by)) の判断（あなたの #\($c.number)「\($c.title)」）: \(decisiontext)" + (gist as $g | if $g == "" then "" else " — " + $g end)
                 elif $k == "notice" then "📣 \(who(by)) からのお知らせ（#\($c.number)「\($c.title)」）" + withgist
                 elif $k == "log" then "🤖 \(who(by)) が、あなたの #\($c.number)「\($c.title)」に作業記録を残しました" + withgist
                 elif $k == "edit" then "✏️ \(who(by)) が、あなたの #\($c.number)「\($c.title)」の作業範囲を直しました"
                 else "💬 \(who(by)) のコメント（#\($c.number)「\($c.title)」）" + withgist end) } ]

    # 4. ほかの作業カードに書かれた、自分あてのお知らせ
  + [ $recent[] | select(inlist($mynums; .number) | not) as $c
      | $c.comments[] | select(.createdAt > SINCE and by != ME and kindof == "notice" and mentions(ME))
      | { key: "cm-\($c.number)-\(.createdAt)-\(by)", at: .createdAt,
          text: "📣 \(who(by)) からのお知らせ（#\($c.number)「\($c.title)」・担当 \(who($c.owner))）" + withgist } ]

    # 5. main に入った変更が、自分の触るファイルに関係する
  + [ ($r.merged.nodes // [])[] | select(.mergedAt != null and .mergedAt > SINCE and by != ME) as $p
      | [ ($p.files.nodes // [])[] | .path ] as $pf
      | $mine[] as $m
      | ([ $m.files[] as $x | $pf[] as $y | select(fover($x; $y)) | $y ] | unique) as $hit
      | select(($hit | length) > 0)
      | { key: "merged-\($p.number)-\($m.number)", at: $p.mergedAt,
          text: "📦 \(MAINB) に #\($p.number)「\($p.title)」（\(who($p | by))）がマージされました。あなたの #\($m.number) が触るファイル（\($hit[0:4] | join(", "))\(if ($hit | length) > 4 then " ほか" else "" end)）に関係します。sync で最新を受け取ってください。" } ]

    # 6. 自分のプルリクエストが、main とコンフリクトしている（同じものは 1 回だけ伝える）
  + [ $prs[] | select(.mergeable == "CONFLICTING" and ((.card != null and inlist($mynums; .card)) or .author == ME))
      | { key: "conflict-\(.number)", at: "",
          text: "⚠ あなたのプルリクエスト #\(.number)「\(.title)」が、\(MAINB) とコンフリクトしています。sync で最新を受け取り、コンフリクトを解消してください。" } ]
  )
| map(. as $it | select(inlist(SEEN; $it.key) | not))
| unique_by(.key) | sort_by(.at)
| "KEYS:" + (map(.key) | join(" ")) + "\n" + (map("- " + .text) | join("\n"))
