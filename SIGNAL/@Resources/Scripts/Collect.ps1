[CmdletBinding()]
param(
    [switch] $Force,
    [switch] $NoRun,
    [string] $CacheDirectory = '',
    [string] $SourcesPath = '',
    [string] $SettingsPath = ''
)
$ErrorActionPreference = 'Stop'
if (!$CacheDirectory) { $CacheDirectory = Join-Path $PSScriptRoot '..\Cache' }
if (!$SettingsPath) { $SettingsPath = Join-Path $PSScriptRoot '..\Config\Settings.ini' }
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Headers = @{ 'User-Agent' = 'SIGNAL-Rainmeter/1.0 (public feed reader)'; 'Accept' = '*/*' }
$MaxItems = 24
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$Intervals = [ordered]@{github_trending=60; trending_developers=60; tech_news=20; ai_ml=30; software_releases=120; hacker_news=30; dev_articles=45; project_discovery=60}

function ReadSettings([string]$Path) {
    $values = @{}
    foreach ($line in (Get-Content -LiteralPath $Path -Encoding UTF8)) {
        if ($line -match '^\s*([^;#\[=][^=]*?)\s*=\s*(.*?)\s*$') { $values[$Matches[1].Trim()] = $Matches[2] }
    }
    return $values
}
function SourceList($Settings, [string]$Prefix) {
    foreach ($key in ($Settings.Keys | Where-Object { $_ -match ('^' + [regex]::Escape($Prefix) + '\d+$') } | Sort-Object { [int]($_ -replace '^\D+', '') })) {
        $pair = $Settings[$key] -split '\|', 2
        if ($pair.Count -eq 2 -and $pair[0].Trim() -and (SafeUrl $pair[1].Trim())) {
            [pscustomobject]@{name=$pair[0].Trim();url=$pair[1].Trim()}
        }
    }
}

function Clean([object]$Value) {
    if ($null -eq $Value) { return '' }
    $v = [Net.WebUtility]::HtmlDecode(([string]$Value -replace '<[^>]*>', ' '))
    return (($v -replace '[\p{Cc}\p{Cf}]', ' ' -replace '\s+', ' ').Trim())
}
function SafeUrl([object]$Value) {
    $url = [string]$Value
    if ($url -match '^https?://[^\s"<>\[\]{}|\\#]+(?:#[^\s"<>\[\]{}|\\]*)?$') {
        $uri = $null
        if ([Uri]::TryCreate($url, [UriKind]::Absolute, [ref]$uri) -and $uri.Host -and -not $uri.UserInfo) {
            # Rainmeter interprets paired # characters as variables in actions.
            $builder = New-Object UriBuilder($uri)
            $builder.Fragment = ''
            return $builder.Uri.AbsoluteUri
        }
    }
    return ''
}
function Item([object]$Title, [object]$Url, [object]$Source, [object]$Detail='', [object]$Date='') {
    $t = Clean $Title; $u = SafeUrl $Url
    if (!$t -or !$u) { return }
    $d = ''
    if ($Date) { try { $d = ([DateTimeOffset]::Parse([string]$Date)).ToUniversalTime().ToString('o') } catch {} }
    return [pscustomobject]@{title=$t; url=$u; source=(Clean $Source); detail=(Clean $Detail); published=$d}
}
function Web([string]$Url) {
    Invoke-WebRequest -Uri $Url -Headers $Headers -UseBasicParsing -TimeoutSec 10 -MaximumRedirection 3
}
function Json([string]$Url) {
    Invoke-RestMethod -Uri $Url -Headers $Headers -TimeoutSec 10 -MaximumRedirection 3
}
function ReadCache([string]$Key) {
    $path = Join-Path $CacheDirectory "$Key.json"
    if (Test-Path -LiteralPath $path) {
        try { return (Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json) } catch {}
    }
    return $null
}
function WriteCache([string]$Key, [object]$Document) {
    $path = Join-Path $CacheDirectory "$Key.json"
    $temp = "$path.$PID.tmp"
    [IO.File]::WriteAllText($temp, ($Document | ConvertTo-Json -Depth 6 -Compress), $Utf8)
    if ([IO.File]::Exists($path)) {
        $backup = "$temp.bak"
        [IO.File]::Replace($temp, $path, $backup)
        try { [IO.File]::Delete($backup) } catch {}
    }
    else { [IO.File]::Move($temp, $path) }
}
function Normalize([object[]]$Items) {
    $seen = @{}
    $results = @()
    foreach ($entry in $Items) {
        if (!$entry -or !$entry.title -or !$entry.url) { continue }
        $key = $entry.url.TrimEnd('/').ToLowerInvariant()
        if (!$seen.ContainsKey($key)) { $seen[$key] = $true; $results += $entry }
        if ($results.Count -ge $MaxItems) { break }
    }
    return $results
}
function GitHubSearch([string]$Query) {
    $q = [Uri]::EscapeDataString($Query)
    $data = Json "https://api.github.com/search/repositories?q=$q&sort=stars&order=desc&per_page=24"
    foreach ($r in $data.items) {
        Item $r.full_name $r.html_url 'GitHub REST' "$($r.language) | $($r.stargazers_count) stars" $r.updated_at
    }
}
function ParseTrending([string]$Html, [switch]$Developers) {
    $blocks = [regex]::Matches($Html, '(?is)<article\b[^>]*class="[^"]*Box-row[^"]*"[^>]*>.*?</article>')
    foreach ($block in $blocks) {
        $s = $block.Value
        if ($Developers) {
            $m = [regex]::Match($s, '(?is)<h[1-3]\b[^>]*>\s*<a\b[^>]*href="(/[^/"?#]+)"[^>]*>(.*?)</a>')
            if (!$m.Success) { continue }
            $handle = $m.Groups[1].Value.TrimStart('/')
            if ($handle -notmatch '^[A-Za-z0-9][A-Za-z0-9-]{0,38}$') { continue }
            $name = Clean $m.Groups[2].Value
            Item $name ("https://github.com/" + $handle) 'GitHub Trending' ("@" + $handle)
        } else {
            $m = [regex]::Match($s, '(?is)<h[1-3]\b[^>]*>\s*<a\b[^>]*href="(/[^/"?#]+/[^/"?#]+)"[^>]*>')
            if (!$m.Success) { continue }
            $repo = $m.Groups[1].Value.TrimStart('/')
            $lang = [regex]::Match($s, '(?is)itemprop="programmingLanguage"[^>]*>(.*?)</span>').Groups[1].Value
            $stars = [regex]::Match($s, '(?is)([\d,]+)\s+stars?\s+today').Groups[1].Value
            $detail = @((Clean $lang), $(if($stars){"$stars stars today"})) | Where-Object { $_ }
            Item $repo ("https://github.com/" + $repo) 'GitHub Trending' ($detail -join ' | ')
        }
    }
}
function Trending {
    try {
        $list = @(ParseTrending (Web 'https://github.com/trending?since=daily').Content)
        if ($list.Count -gt 0) { return $list }
    } catch {}
    $since = (Get-Date).ToUniversalTime().AddDays(-7).ToString('yyyy-MM-dd')
    return @(GitHubSearch "created:>$since stars:>10")
}
function Developers {
    try {
        $list = @(ParseTrending (Web 'https://github.com/trending/developers?since=daily').Content -Developers)
        if ($list.Count -gt 0) { return $list }
    } catch {}
    $repos = (ReadCache 'github_trending').items
    foreach ($r in $repos) {
        if ($r.title -match '^([A-Za-z0-9][A-Za-z0-9-]{0,38})/[^/]+$') {
            $owner = $Matches[1]
            Item $owner "https://github.com/$owner" 'Trending repo owner' 'Derived from repository feed'
        }
    }
}
function ParseFeed([string]$XmlText, [string]$Name) {
    $settings = New-Object System.Xml.XmlReaderSettings
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $sr = New-Object IO.StringReader($XmlText)
    $reader = [Xml.XmlReader]::Create($sr, $settings)
    try { $xml = New-Object Xml.XmlDocument; $xml.XmlResolver = $null; $xml.Load($reader) }
    finally { $reader.Dispose(); $sr.Dispose() }
    foreach($node in $xml.SelectNodes("//*[local-name()='item' or local-name()='entry']")) {
        $title = $node.SelectSingleNode("./*[local-name()='title']")
        $links = $node.SelectNodes("./*[local-name()='link']")
        $url = ''
        foreach ($link in $links) {
            if ($link.Attributes['href']) {
                if (!$link.Attributes['rel'] -or $link.Attributes['rel'].Value -eq 'alternate') { $url = $link.Attributes['href'].Value; break }
            } elseif ($link.InnerText) { $url = $link.InnerText; break }
        }
        $date = $node.SelectSingleNode("./*[local-name()='published' or local-name()='pubDate' or local-name()='updated' or local-name()='date']")
        if ($title) { Item $title.InnerText $url $Name '' $(if($date){$date.InnerText}) }
    }
}
function Feeds([object[]]$Sources) {
    $list = @()
    foreach ($feed in $Sources) {
        try { $list += @(ParseFeed (Web $feed.url).Content $feed.name | Select-Object -First 12) } catch {}
    }
    $list | Sort-Object published -Descending
}
function HN([string]$Kind) {
    $ids = @(Json "https://hacker-news.firebaseio.com/v0/$Kind.json")
    foreach ($id in ($ids | Select-Object -First 16)) {
        try {
            $r = Json "https://hacker-news.firebaseio.com/v0/item/$id.json"
            if (!$r -or $r.deleted -or $r.dead -or !$r.title) { continue }
            $url = $r.url
            if (!$url) { $url = "https://news.ycombinator.com/item?id=$id" }
            Item $r.title $url 'Hacker News' "$($r.score) points | $($r.descendants) comments" ([DateTimeOffset]::FromUnixTimeSeconds([long]$r.time).ToString('o'))
        } catch { break }
    }
}
function DevArticles {
    $articles = @(Json 'https://dev.to/api/articles?top=7&per_page=24')
    foreach ($r in $articles) {
        Item $r.title $r.url 'DEV' "$($r.user.username) | $($r.public_reactions_count) reactions" $r.published_at
    }
}
function Due($Old, [int]$Minutes, [switch]$Manual) {
    if (!$Old -or !$Old.attempted) { return $true }
    try { $age = ([DateTimeOffset]::UtcNow - [DateTimeOffset]::Parse($Old.attempted)).TotalMinutes } catch { return $true }
    if ($Manual) { return ($age -ge 2) }
    if ($Old.status -ne 'ok') { return ($age -ge [Math]::Min($Minutes, 15)) }
    return ($age -ge $Minutes)
}
function RefreshCategory([string]$Key, [int]$Minutes, [scriptblock]$Collect) {
    $old = ReadCache $Key
    if (!(Due $old $Minutes -Manual:$Force)) { return }
    $attempted = [DateTimeOffset]::UtcNow.ToString('o')
    try {
        $items = @(Normalize @(& $Collect))
        if (!$items.Count) { throw 'No usable records returned' }
        WriteCache $Key ([ordered]@{category=$Key; updated=[DateTimeOffset]::UtcNow.ToString('o'); attempted=$attempted; status='ok'; items=$items})
        Write-Output "$Key : $($items.Count) items"
    } catch {
        $previous = @(); $updated = ''
        if ($old) { $previous = @($old.items | Where-Object { $_ }); $updated = [string]$old.updated }
        WriteCache $Key ([ordered]@{category=$Key; updated=$updated; attempted=$attempted; status='stale'; items=$previous})
        Write-Output "$Key : unavailable; retained $($previous.Count)"
    }
}
if ($NoRun) { return }
[IO.Directory]::CreateDirectory($CacheDirectory) | Out-Null
$mutex = New-Object Threading.Mutex($false, 'Local\SIGNAL_FeedCollector')
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (!$locked) { return }
    $settings = ReadSettings $SettingsPath
    $intervalKeys = @{github_trending='RefreshGitHubTrending';trending_developers='RefreshTrendingDevelopers';tech_news='RefreshTechNews';ai_ml='RefreshAiMl';software_releases='RefreshSoftwareReleases';hacker_news='RefreshHackerNews';dev_articles='RefreshDevArticles';project_discovery='RefreshProjectDiscovery'}
    foreach ($key in $intervalKeys.Keys) {
        $n = 0
        if ([int]::TryParse($settings[$intervalKeys[$key]], [ref]$n)) { $Intervals[$key] = [Math]::Max(5, [Math]::Min(1440, $n)) }
    }
    $sources = @{tech_news=@(SourceList $settings 'TechNews');ai_ml=@(SourceList $settings 'AiMl');software_releases=@(SourceList $settings 'Release')}
    if ($SourcesPath) { $sources = Get-Content -LiteralPath $SourcesPath -Raw -Encoding UTF8 | ConvertFrom-Json }
    RefreshCategory 'github_trending' $Intervals.github_trending { Trending }
    RefreshCategory 'trending_developers' $Intervals.trending_developers { Developers }
    RefreshCategory 'tech_news' $Intervals.tech_news { Feeds $sources.tech_news }
    RefreshCategory 'ai_ml' $Intervals.ai_ml { Feeds $sources.ai_ml }
    RefreshCategory 'software_releases' $Intervals.software_releases { Feeds $sources.software_releases }
    RefreshCategory 'hacker_news' $Intervals.hacker_news { HN 'topstories' }
    RefreshCategory 'dev_articles' $Intervals.dev_articles { DevArticles }
    RefreshCategory 'project_discovery' $Intervals.project_discovery { HN 'showstories' }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}

