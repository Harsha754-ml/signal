-- Run from the project root after creating tests/runtime/Cache and Scripts.
local base='tests/runtime/'
local json=dofile('SIGNAL/@Resources/Scripts/Json.lua')
local function write(path,data) local f=assert(io.open(path,'wb')); assert(f:write(data)); f:close() end
local function check(x,label) assert(x,'FAIL: '..label); print('PASS: '..label) end
local function get(path) local f=assert(io.open(path,'rb')); local s=f:read('*a'); f:close(); return s end
write(base..'Scripts/Json.lua',get('SIGNAL/@Resources/Scripts/Json.lua'))
local opts, bangs={},{}
local variables={['@']=base,WORKAREAHEIGHT='900',WORKAREAWIDTH='1600',Layout='auto',TextColor='255,255,255,255',MutedColor='200,200,200,255',BackgroundAlpha='0'}
SKIN={GetVariable=function(_,k,d) return variables[k] or d end,
      SetOption=function(_,m,k,v) opts[m]=opts[m] or {}; opts[m][k]=v end,
      Bang=function(_,...) bangs[#bangs+1]={...} end}
local function fixture(prefix,status)
    local items={}
    for i=1,9 do items[i]={title=prefix..' '..i,url='https://example.com/'..prefix..'/'..i,source='Test',detail='Fixture',published=''} end
    return json.encodeItems(items):gsub('^{','{"status":"'..(status or 'ok')..'","updated":"2026-12-29T12:00:00Z",')
end
local categories={'github_trending','trending_developers','tech_news','ai_ml','software_releases','hacker_news','dev_articles','project_discovery'}
for _,v in ipairs(categories) do write(base..'Cache/'..v..'.json',fixture(v)) end
write(base..'Cache/watchlist.json','{"items":[]}')
local escaped=json.decode('{"text":"A\\u0026B \\uD83D\\uDE80","n":-12.5,"valid":true}')
check(escaped.text=='A&B '..string.char(240,159,154,128) and escaped.n==-12.5 and escaped.valid,'JSON Unicode and number decoding')
dofile('SIGNAL/@Resources/Scripts/Controller.lua')
Initialize(); Update(); OnFinish()
check(opts.Background.W=='420' and opts.Background.SolidColor=='0,0,0,0','expanded and truly transparent')
check(opts.GitHeader.Text=='GitHub' and opts.NewsHeader.Text=='Tech news','two primary feeds visible together')
check(tonumber(opts.GitHeader.Y)<tonumber(opts.NewsHeader.Y) and tonumber(opts.NewsHeader.Y)<tonumber(opts.Dropdown.Y),'repositories, news, then dropdown')
check(opts.GitRow1.Text=='github_trending 1' and opts.NewsRow1.Text=='tech_news 1','independent cached feeds')
check(opts.GitRow4.Hidden=='1' and opts.NewsRow4.Hidden=='1' and opts.MoreHeader.Hidden=='1','three rows per primary feed; extra feed hidden')
check(not opts.Wordmark and not opts.Size and not opts.Tab1,'no branding, size control or category tabs')
check(opts.GitSave1.Hidden=='1' and opts.Footer.Hidden=='1' and opts.Refresh.Hidden=='1','minimal healthy state hides save and status controls')
variables.ExpandedWidth='300'; Select(0); check(opts.Background.W=='300' and opts.GitRow1.W=='282','narrow layout gives titles nearly full width')
variables.ExpandedWidth='420'; Select(0)
Page('Git',1); check(opts.GitRow1.Text=='github_trending 4' and opts.NewsRow1.Text=='tech_news 1','independent paging')
Page('Git',-1); Open('Git',1); check(bangs[#bangs][1]=='["https://example.com/github_trending/1"]','safe source action')
ToggleSave('Git',1); check(json.decode(get(base..'Cache/watchlist.json')).items[1].title=='github_trending 1','watchlist saved')
local preHeight=tonumber(opts.Background.H)
ToggleDropdown()
check(opts.Menu1.Hidden=='0' and opts.Menu7.Hidden=='0' and opts.Menu8.Hidden=='1' and tonumber(opts.Background.H)>preHeight,'seven additional categories expand below news')
Select(9)
check(opts.MoreHeader.Text=='Personal Watchlist' and opts.MoreRow1.Text=='github_trending 1' and opts.Menu1.Hidden=='1','dropdown selects watchlist')
ToggleSave('More',1)
check(#json.decode(get(base..'Cache/watchlist.json')).items==0 and opts.MoreEmpty.Hidden=='0','watchlist removal')
for _,i in ipairs({2,4,5,6,7,8}) do ToggleDropdown(); Select(i); check(opts.MoreRow1.Text==categories[i]..' 1','dropdown category '..i) end
ToggleDropdown(); check(opts.Menu8.Hidden=='0','hide additional feed option available')
Select(0); check(opts.MoreHeader.Hidden=='1' and opts.GitRow1.Hidden=='0' and opts.NewsRow1.Hidden=='0','close additional feed without hiding primary feeds')
variables.WORKAREAHEIGHT='650'; ToggleDropdown(); check(opts.Background.W=='380' and opts.GitRow3.Hidden=='1' and opts.NewsRow3.Hidden=='1','automatic compact mode without size button')
variables.WORKAREAHEIGHT='1000'; ToggleDropdown(); check(opts.Background.W=='420' and opts.GitRow3.Hidden=='0','automatic expanded mode')
write(base..'Cache/tech_news.json',fixture('tech_news','stale'))
Initialize(); Update(); OnFinish(); check(opts.Footer.Text=='Offline / cached feeds','stale feed status visible')
write(base..'Cache/tech_news.json','{ broken')
Initialize(); Update(); OnFinish(); check(opts.NewsEmpty.Hidden=='0' and opts.GitRow1.Hidden=='0','malformed news cache does not affect GitHub')
print('All revised controller checks passed.')
