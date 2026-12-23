# 共同作業キット: 作業カード 1 枚の中身と記録を、AI が読みやすい文章にする
def strip: gsub("<!--[\\s\\S]*?-->"; "") | gsub("</?sub>"; "") | gsub("^\\s+|\\s+$"; "") | gsub("\\n{3,}"; "\n\n");
def t: fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M");

"# 作業カード（Issue）#\(.number)「\(.title)」",
"状態: \(if .state == "OPEN" then "進行中" elif .stateReason == "NOT_PLANNED" then "閉じている（見送り・統合）" else "完了" end)"
  + " ／ ラベル: \([ .labels[].name ] | join("、"))"
  + " ／ 担当: @\(([ .assignees[].login ] | first) // .author.login)"
  + " ／ 作成: \(.createdAt | t)",
"ブランチ: card-\(.number) ／ URL: \(.url)",
"",
(.body | strip),
"",
"---- 記録・判断・コメント（古い順） ----",
(if (.comments | length) == 0 then "（まだありません）"
 else (.comments[] | "", "■ \(.createdAt | t)  @\(.author.login)", (.body | strip)) end)
