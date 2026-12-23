# 共同作業キット: プルリクエストの要点を、AI が読みやすい文章にする
def strip: gsub("<!--[\\s\\S]*?-->"; "") | gsub("</?sub>"; "") | gsub("^\\s+|\\s+$"; "") | gsub("\\n{3,}"; "\n\n");

"# プルリクエスト #\(.number)「\(.title)」",
"担当: @\(.author.login) ／ ブランチ: \(.headRefName) ／ 状態: \(if .state == "OPEN" and .isDraft then "下書き（まだ作業の途中。下書きのあいだはマージしない）" elif .state == "OPEN" then "確認待ち" elif .state == "MERGED" then "マージ済み" else "閉じている" end)"
  + " ／ main とのコンフリクト: \(if .mergeable == "CONFLICTING" then "あり" elif .mergeable == "MERGEABLE" then "なし" else "確認中" end)",
"変更: \(.changedFiles) ファイル（+\(.additions) 行 / -\(.deletions) 行） ／ URL: \(.url)",
"",
(.body | strip),
"",
"---- 変えたファイル ----",
(.files[] | "- \(.path)（+\(.additions) / -\(.deletions)）")
