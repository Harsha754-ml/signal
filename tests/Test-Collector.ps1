$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$testCache=Join-Path $PSScriptRoot 'runtime\Cache'
New-Item -ItemType Directory -Force $testCache | Out-Null
. (Join-Path $root 'SIGNAL\@Resources\Scripts\Collect.ps1') -NoRun -CacheDirectory $testCache
function Assert($Condition, [string]$Label) { if (!$Condition) { throw "FAIL: $Label" }; Write-Host "PASS: $Label" }
$config=ReadSettings (Join-Path $root 'SIGNAL\@Resources\Config\Settings.ini')
Assert ($config.BackgroundAlpha -eq '0' -and $config.RefreshGitHubTrending -eq '60') 'Central Settings.ini loaded'
Assert (@(SourceList $config 'TechNews').Count -eq 2 -and @(SourceList $config 'AiMl').Count -eq 3 -and @(SourceList $config 'Release').Count -eq 6) 'All original feed sources migrated to Settings.ini'
$sample='<rss version="2.0"><channel><item><title>Example &amp; test</title><link>https://example.com/article</link><pubDate>Tue, 29 Dec 2026 12:00:00 GMT</pubDate></item></channel></rss>'
$r=@(ParseFeed $sample 'RSS')
Assert ($r.Count -eq 1 -and $r[0].title -eq 'Example & test' -and $r[0].source -eq 'RSS') 'RSS parsing'
$atom='<feed xmlns="http://www.w3.org/2005/Atom"><entry><title>Version 1</title><link rel="alternate" href="https://github.com/x/y/releases/tag/v1"/><updated>2026-12-29T10:00:00Z</updated></entry></feed>'
$a=@(ParseFeed $atom 'Release')
Assert ($a.Count -eq 1 -and $a[0].url -like 'https://github.com/*') 'Atom parsing'
$html='<article class="Box-row"><h2><a href="/example/project">example/project</a></h2><span itemprop="programmingLanguage">Python</span><span>112 stars today</span></article>'
$g=@(ParseTrending $html)
Assert ($g.Count -eq 1 -and $g[0].title -eq 'example/project' -and $g[0].detail -match '112') 'GitHub trending parsing'
$dev='<article class="Box-row"><h1><a href="/example">Example Dev</a></h1></article>'
$d=@(ParseTrending $dev -Developers)
Assert ($d.Count -eq 1 -and $d[0].url -eq 'https://github.com/example') 'GitHub developer parsing'
Assert (@(Normalize @($r[0],$r[0],$a[0])).Count -eq 2) 'Deduplication'
Assert (!(SafeUrl 'file:///C:/bad') -and !(SafeUrl 'https://example.com/[!bad]')) 'Unsafe links rejected'
$key='test_fixture'
WriteCache $key ([ordered]@{category=$key;updated='2026-12-29T00:00:00Z';attempted='2000-01-01T00:00:00Z';status='ok';items=$r})
RefreshCategory $key 10 { throw 'offline' }
$c=ReadCache $key
Assert ($c.status -eq 'stale' -and $c.items.Count -eq 1 -and $c.updated -eq '2026-12-29T00:00:00Z') 'Offline cache retained after failed refresh'
Assert (!(Due $c 20) -and !(Due $c 20 -Manual)) 'Retry and manual cooldown'
WriteCache $key ([ordered]@{category=$key;updated='';attempted='2000-01-01T00:00:00Z';status='stale';items=@()})
RefreshCategory $key 10 { $r; $a }
$c=ReadCache $key
Assert ($c.status -eq 'ok' -and $c.items.Count -eq 2) 'Successful refresh replaces cache atomically'
