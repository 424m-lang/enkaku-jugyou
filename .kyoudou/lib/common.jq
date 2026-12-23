# 共同作業キット: jq の共通の道具（status.jq と inbox.jq の前に付け足して使う）
# 先に ME / LEADERS の定義が必要。

def trim: gsub("^[\\s　]+|[\\s　]+$"; "");
def marker($k): ([ (.body // "") | capture("<!-- kyoudou:" + $k + " (?<v>[^\\n]*?) -->") | .v ] | first) // "";
def splitlist: split("|") | map(trim) | map(select(length > 0));
def ago:
  (now - (sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601)) as $s
  | if $s < 60 then "たった今"
    elif $s < 3600 then "\(($s / 60) | floor)分前"
    elif $s < 86400 then "\(($s / 3600) | floor)時間前"
    else "\(($s / 86400) | floor)日前" end;

# ファイルの重なり: ワイルドカードより前の部分で、どちらかがもう一方の中に入っていれば重なり
def fbase: trim | gsub("\\\\"; "/") | sub("^\\./"; "") | split("*")[0] | sub("/+$"; "") | ascii_downcase;
def fover($a; $b): ($a | fbase) as $x | ($b | fbase) as $y
  | $x == "" or $y == "" or $x == $y or ($y | startswith($x + "/")) or ($x | startswith($y + "/"));

# 画面・機能の重なり: 同じ名前か、片方がもう片方を含む
def anorm: trim | ascii_downcase;
def aover($a; $b): ($a | anorm) as $x | ($b | anorm) as $y
  | $x == $y or (($x | length) >= 2 and ($y | length) >= 2 and (($x | contains($y)) or ($y | contains($x))));

# 作業記録の要点（最初の数行）
def gist: (.body // "") | split("\n") | map(trim)
  | map(select(length > 0 and (startswith("<!--") | not) and (startswith("#") | not) and (startswith("<sub>") | not) and . != "---"
               and (test("^\\*\\*[^*]+\\*\\*[:：]?$") | not)))
  | map(gsub("\\*\\*"; "") | sub("^[-*] "; ""))
  | .[0:3] | join(" ／ ")
  | if length > 110 then .[0:110] + "…" else . end;

def leaders: LEADERS | split(",") | map(trim) | map(select(length > 0));
# GitHub のユーザー名は、大文字・小文字を区別しない（Web 版・ボードと同じ）
def isleader($l): (leaders | map(ascii_downcase) | index($l | ascii_downcase)) != null;
def who($l): "@" + $l + (if $l == ME then "（あなた）" else "" end);

def overlap($a; $b):
  { a: $a.number, b: $b.number,
    areas: ([ $a.areas[] as $x | $b.areas[] as $y | select(aover($x; $y))
              | (if ($x | anorm) == ($y | anorm) then $x else "\($x)／\($y)" end) ] | unique),
    files: ([ $a.files[] as $x | $b.files[] as $y | select(fover($x; $y))
              | (if $x == $y then $x else "\($x) ↔ \($y)" end) ] | unique) }
  | select((.areas | length) > 0 or (.files | length) > 0);

def pairtext:
  [ (if (.areas | length) > 0 then "画面・機能「" + (.areas[0:5] | join("」「")) + "」" else empty end),
    (if (.files | length) > 0 then "ファイル " + (.files[0:5] | join(", ")) + (if (.files | length) > 5 then " ほか" else "" end) else empty end) ]
  | join("、");
