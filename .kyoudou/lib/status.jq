# 共同作業キット: メンバーの作業状況を文章にする（gh api graphql の結果を読む）
# kyoudou が、先頭に ME / LEADERS / PROJECT / BRANCH / MAINB / CUR / MODE / TARGET / PROTO の定義を付け足す。

# 共通の道具（trim・重なりの判定など）は common.jq にある（kyoudou が先に付け足す）

def cardline:
  "- #\(.number)「\(.title)」 担当 \(who(.owner)) ／ 状態: \(.state)"
  + (if (.prs | length) > 0
     then " ／ プルリクエスト" + ([ .prs[] | "#\(.number)" + (if .draft then "（下書き）" else "" end) + (if .mergeable == "CONFLICTING" then "（main とコンフリクトあり）" else "" end) ] | join("、"))
     else "" end)
  + "\n    作業範囲: " + (if (.areas | length) > 0 then (.areas | join("、")) else "（未記入）" end)
  + (if (.planned | length) > 0 then " ／ ファイル（予定）: " + (.planned | join(", ")) else "" end)
  + (if (.prs | length) > 0 then " ／ 実際に変えたファイル: \([ .prs[].files[] ] | unique | length)件" else "" end)
  + (if .lastlog
     then "\n    最新の作業記録（\(.lastlog.createdAt | ago)・\(who(.lastlog.author.login // "?"))）: \(.lastlog | gist)"
     else "\n    作業記録: まだありません" end);

.data.repository as $r
| [ $r.pullRequests.nodes[]
    | { number, title, url, mergeable,
        draft: (.isDraft // false),
        branch: .headRefName,
        author: (.author.login // "?"),
        card: ([ (.headRefName | capture("^card-(?<n>[0-9]+)") | .n | tonumber) ] + [ .closingIssuesReferences.nodes[]?.number ] | first),
        files: [ (.files.nodes // [])[] | .path ] } ] as $prs
| [ $r.issues.nodes[]
    | . as $i
    | [ .labels.nodes[].name ] as $L
    | [ $prs[] | select(.card == $i.number) ] as $mine
    | (marker("areas") | splitlist) as $areas
    | (marker("files") | splitlist) as $planned
    | ([ .comments.nodes[] | select((.body // "") | contains("kyoudou:log")) ] | last) as $log
    | { number, title, url,
        owner: (([ .assignees.nodes[].login ] | first) // .author.login // "?"),
        areas: $areas,
        planned: $planned,
        files: (($planned + [ $mine[].files[] ]) | unique),
        decision: (if ($L | index("保留")) != null then "保留"
                   elif ($L | index("採用")) != null then "採用"
                   else "採用待ち" end),
        prs: $mine,
        # 下書きのプルリクエストは、まだ作業の途中（マージしない）
        ready: [ $mine[] | select(.draft | not) ],
        lastlog: $log }
    | .state = (if .decision == "保留" then "保留"
                elif .decision == "採用" then (if (.ready | length) > 0 then "確認待ち" elif (.prs | length) > 0 then "作業中（下書きのプルリクエストあり）" else "作業中" end)
                else "採用待ち" + (if (.ready | length) > 0 then "（プルリクエストあり）" elif (.prs | length) > 0 then "（下書きのプルリクエストあり）" elif .lastlog then "（試作中）" else "" end) end) ]
  as $cards
| ($cards | map(select(.decision != "保留"))) as $active
| [ range(0; $active | length) as $i | range($i + 1; $active | length) as $j | overlap($active[$i]; $active[$j]) ] as $pairs
| if MODE == "overlaps" then
    ([ $pairs[] | select(.a == TARGET or .b == TARGET) ] as $hits
     | if ($hits | length) == 0 then
         "作業範囲が重なる作業カードは見つかりませんでした（画面・機能とファイルの名前で比べた結果です。内容の重なりは AI が確かめてください）。"
       else
         "⚠ ほかの作業カードと作業範囲が重なっている可能性があります:\n"
         + ([ $hits[]
              | (if .a == TARGET then .b else .a end) as $o
              | ([ $cards[] | select(.number == $o) ] | first) as $oc
              | "- #\($o)「\($oc.title)」（担当 \(who($oc.owner))・\($oc.state)）: \(pairtext)" ] | join("\n"))
         + "\n→ 担当者どうしで相談するか、範囲を分けるかを、ユーザーに決めてもらってください。"
       end)
  else
    ( [ "## 共同作業の状況 — \(PROJECT)",
        "あなた: @\(ME)" + (if isleader(ME) then "（リーダー）" else "" end)
          + " ／ リーダー: " + (if (leaders | length) > 0 then (leaders | map("@" + .) | join("、")) else "（未設定）" end)
          + " ／ いまのブランチ: \(BRANCH)" + (if BRANCH == MAINB then "（みんなの正式な最新版）" else "" end),
        (if CUR != null then
           ([ $cards[] | select(.number == CUR) ] | first) as $c
           | if $c then
               "いま取り組んでいる作業カード: #\(CUR)「\($c.title)」（\($c.state)）"
               + (if $c.decision == "採用待ち" then
                    (if PROTO == "no" then " ※まだ採用前です。このリポジトリでは、採用されるまで実装を始めません。"
                     else " ※まだ採用前です（試作として進めてよい）。" end)
                  else "" end)
             else "いまのブランチは作業カード #\(CUR) のものですが、このカードはすでに閉じています（完了・見送り・統合のどれか）。" end
         else "いまは作業カードのブランチにいません。新しく作業するときは、まず作業カードを作ります。" end),
        "",
        "### 進行中の作業カード（Issue）: \($cards | length)件",
        (if ($cards | length) == 0 then "（いまはありません）" else ($cards | map(cardline) | join("\n")) end),
        "",
        "### ⚠ 作業範囲が重なりそうな組み合わせ",
        (if ($pairs | length) == 0 then "（画面・機能とファイルの名前で比べた範囲では、作業範囲の重なりは見つかりませんでした）"
         else ([ $pairs[] | "- #\(.a) と #\(.b): \(pairtext)" ] | join("\n")) end),
        "",
        "### 最近、\(MAINB) にマージされた変更",
        (if ($r.merged.nodes | length) == 0 then "（まだありません）"
         else ([ $r.merged.nodes[] | "- \(.title)（プルリクエスト #\(.number)・\(who(.author.login // "?"))・\(.mergedAt | ago)）" ] | join("\n")) end)
      ]
      + (if isleader(ME) then
           [ "",
             "### リーダーの判断待ち",
             ([ $cards[] | select(.decision == "採用待ち") ] as $w
              | if ($w | length) == 0 then "（ありません）"
                else ([ $w[] | "- #\(.number)「\(.title)」 \(who(.owner))" + (if (.ready | length) > 0 then "（プルリクエストあり）" elif (.prs | length) > 0 then "（下書きのプルリクエストあり）" else "" end) ] | join("\n")) end),
             ([ $cards[] | select(.decision == "採用" and (.ready | length) > 0) ] as $m
              | if ($m | length) == 0 then empty
                else "\n### マージ待ち（採用済みで、プルリクエストが出ているもの。下書きは除く）\n"
                     + ([ $m[] | "- #\(.number)「\(.title)」 → プルリクエスト " + ([ .ready[] | "#\(.number)" ] | join("、")) ] | join("\n")) end),
             ([ $prs[] | select(.branch | startswith("kyoudou-")) ] as $k
              | if ($k | length) == 0 then empty
                else "\n### 共同作業キットのプルリクエスト（作業カードなし。確かめて merge --kit 番号 でマージ）\n"
                     + ([ $k[] | "- プルリクエスト #\(.number)「\(.title)」 \(who(.author))"
                          + (if .draft then "（下書き）" else "" end)
                          + (if .mergeable == "CONFLICTING" then "（main とコンフリクトあり）" else "" end) ] | join("\n")) end) ]
         else [] end)
      | join("\n") )
  end
