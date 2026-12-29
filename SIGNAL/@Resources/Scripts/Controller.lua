local categories={
 {'github_trending','GitHub Trending','GITHUB'},
 {'trending_developers','Trending Developers','DEVELOPERS'},
 {'tech_news','Tech News','TECH NEWS'},
 {'ai_ml','AI & ML','AI / ML'},
 {'software_releases','Software Releases','RELEASES'},
 {'hacker_news','Hacker News','HACKER NEWS'},
 {'dev_articles','DEV Articles','DEV'},
 {'project_discovery','Project Discovery','DISCOVERY'},
 {'watchlist','Personal Watchlist','WATCHLIST'}
}
local root,json,selected,menuOpen,mode,rows,width,height,busy,elapsed,refreshAt,notice,noticeUntil,checkSeconds
local watch,visible,pages,counts,feedStatus
local function opt(m,k,v) SKIN:SetOption(m,k,tostring(v)) end
local function text(m,v) opt(m,'Text',v or '') end
local function hide(m,b) opt(m,'Hidden',b and 1 or 0) end
local function pos(m,x,y,w,h)
    opt(m,'X',x); opt(m,'Y',y); if w then opt(m,'W',w) end; if h then opt(m,'H',h) end
end
local function clean(v)
    return tostring(v or ''):gsub('[%c]',' '):gsub('%[','('):gsub('%]',')'):gsub('#','~')
end
local function safe(url)
    return type(url)=='string' and url:match('^https?://[%w%.%-]+[:/%?%#]?') and not url:find('[%c%s"<>%[%]{}|\\#]') and not url:match('^https?://[^/]+@')
end
local function read(name)
    local f=io.open(root..'Cache\\'..name..'.json','rb')
    if not f then return nil end
    local bytes=f:read('*a'); f:close()
    if #bytes>1048576 then return nil end
    local ok,doc=pcall(json.decode,bytes)
    if ok and type(doc)=='table' and type(doc.items)=='table' then return doc end
end
local function validItems(doc)
    local out={}
    if doc then
        for _,r in ipairs(doc.items) do
            if type(r)=='table' and type(r.title)=='string' and safe(r.url) then out[#out+1]=r end
        end
    end
    return out
end
local function watchIndex(url)
    for i,r in ipairs(watch) do if r.url==url then return i end end
end
local function saveWatch()
    local path=root..'Cache\\watchlist.json'
    local tmp=path..'.tmp'; local backup=path..'.bak'
    local f=io.open(tmp,'wb'); if not f then return false end
    local ok=f:write(json.encodeItems(watch)); f:close()
    if not ok then os.remove(tmp); return false end
    os.remove(backup); local old=os.rename(path,backup)
    if os.rename(tmp,path) then if old then os.remove(backup) end; return true end
    if old then os.rename(backup,path) end
    os.remove(tmp); return false
end
local function loadWatch()
    local doc=read('watchlist')
    if not doc then
        local f=io.open(root..'Cache\\watchlist.json.bak','rb')
        if f then local data=f:read('*a'); f:close(); local ok,v=pcall(json.decode,data); if ok then doc=v end end
    end
    watch=validItems(doc)
end
local moreCategories={2,4,5,6,7,8,9}
local function setting(name,default,lo,hi)
    local n=tonumber(SKIN:GetVariable(name,tostring(default))) or default
    return math.floor(math.max(lo,math.min(hi,n)))
end
local function effectiveLayout()
    local screen=tonumber(SKIN:GetVariable('WORKAREAHEIGHT','900')) or 900
    local screenW=tonumber(SKIN:GetVariable('WORKAREAWIDTH','1440')) or 1440
    local chosen=mode
    if chosen=='auto' then
        chosen=(screen>=setting('AutoMinHeight',800,400,3000) and screenW>=setting('AutoMinWidth',1000,400,5000)) and 'expanded' or 'compact'
    end
    if chosen=='expanded' then return setting('ExpandedWidth',420,300,900),setting('ExpandedRows',3,1,6) end
    return setting('CompactWidth',380,300,900),setting('CompactRows',2,1,6)
end
local function refreshDisplay()
    SKIN:Bang('!UpdateMeter','*'); SKIN:Bang('!Redraw')
end
local function color(m,c) opt(m,'FontColor',SKIN:GetVariable(c,c=='DetailColor' and '185,185,185,220' or '245,245,245,255')) end
local function hideFeed(slot)
    for _,n in ipairs({'Header','Count','Prev','Next','Empty','Rule'}) do hide(slot..n,true) end
    for i=1,6 do for _,n in ipairs({'Row','Meta','Save'}) do hide(slot..n..i,true) end end
    visible[slot]={}
end
local function renderFeed(slot,cat,y,limit)
    hideFeed(slot)
    local doc=cat==9 and {status='local',items=watch} or read(categories[cat][1])
    local items=validItems(doc); local total=#items
    local maxPage=math.max(1,math.ceil(total/limit))
    pages[slot]=math.max(1,math.min(pages[slot] or 1,maxPage))
    counts[slot]=maxPage
    feedStatus[slot]=doc and doc.status or 'missing'
    local p=pages[slot]
    local title=cat==1 and 'GitHub' or cat==3 and 'Tech news' or categories[cat][2]
    text(slot..'Header',title)
    local headingH=math.ceil(setting('HeadingFontSize',11,9,18)*1.5)+3
    pos(slot..'Header',9,y,width-90,headingH)
    hide(slot..'Header',false)
    if maxPage>1 then
        pos(slot..'Count',width-79,y+2,35,headingH); text(slot..'Count',p..'/'..maxPage)
        pos(slot..'Prev',width-43,y,16,headingH); pos(slot..'Next',width-25,y,16,headingH)
        hide(slot..'Count',false); hide(slot..'Prev',false); hide(slot..'Next',false)
        color(slot..'Prev',p>1 and 'TextColor' or 'DetailColor')
        color(slot..'Next',p<maxPage and 'TextColor' or 'DetailColor')
    end
    local rowY=y+headingH+7
    local titleH=math.ceil(setting('ItemFontSize',10,8,18)*1.5)+2
    local metaH=math.ceil(setting('DetailFontSize',8,7,14)*1.5)+2
    local rowH=titleH+metaH+5
    local saveButtons=SKIN:GetVariable('ShowSaveButtons','0')=='1'
    local rowW=width-(saveButtons and 42 or 18)
    for i=1,limit do
        local r=items[(p-1)*limit+i]
        if r then
            visible[slot][i]=r
            pos(slot..'Row'..i,9,rowY,rowW,titleH)
            pos(slot..'Meta'..i,9,rowY+titleH,rowW,metaH)
            pos(slot..'Save'..i,width-29,rowY,20,titleH+metaH)
            text(slot..'Row'..i,clean(r.title))
            local detail=clean(r.detail)
            local source=clean(r.source)
            detail=detail:gsub('%s*|%s*',' · ')
            local meta=cat==1 and source=='GitHub Trending' and detail~='' and detail or source..(detail~='' and ' · '..detail or '')
            local saved=watchIndex(r.url)~=nil
            if saved and not saveButtons then meta=meta..' · saved' end
            text(slot..'Meta'..i,meta)
            text(slot..'Save'..i,saved and '-' or '+')
            color(slot..'Save'..i,saved and 'TextColor' or 'DetailColor')
            opt(slot..'Row'..i,'ToolTipTitle',clean(r.title))
            opt(slot..'Row'..i,'ToolTipText',saved and 'Click to open · Right-click to remove from watchlist' or 'Click to open · Right-click to save')
            hide(slot..'Row'..i,false); hide(slot..'Meta'..i,false); hide(slot..'Save'..i,not saveButtons)
            rowY=rowY+rowH
        end
    end
    if total==0 then
        local message
        if cat==9 then message='Right-click an item to save it.'
        elseif busy then message='Collecting public feeds...'
        elseif doc and doc.status=='stale' then message='Source unavailable. No cached items.'
        else message='No cached items yet.' end
        pos(slot..'Empty',9,rowY,width-18,22); text(slot..'Empty',message); hide(slot..'Empty',false)
        rowY=rowY+25
    end
    pos(slot..'Rule',9,rowY+2,width-18,1); hide(slot..'Rule',false)
    return rowY+13
end
local function render()
    width,rows=effectiveLayout()
    visible={}; feedStatus={}
    local y=renderFeed('Git',1,5,rows)
    y=renderFeed('News',3,y,rows)
    pos('Dropdown',9,y,width-18,22)
    text('Dropdown',menuOpen and 'More  ⌃' or 'More  ⌄')
    y=y+25
    for i=1,8 do hide('Menu'..i,true) end
    hideFeed('More')
    if menuOpen then
        for i,cat in ipairs(moreCategories) do
            pos('Menu'..i,23,y,width-45,25)
            text('Menu'..i,(selected==cat and '> ' or '  ')..categories[cat][2])
            color('Menu'..i,selected==cat and 'TextColor' or 'DetailColor')
            hide('Menu'..i,false)
            y=y+25
        end
        if selected then
            pos('Menu8',23,y,width-45,25); text('Menu8','Hide additional feed'); hide('Menu8',false); y=y+25
        end
    elseif selected then
        y=renderFeed('More',selected,y,setting('MoreRows',3,1,6))
    end
    local status
    if notice and os.time()<noticeUntil then status=notice
    elseif busy then status='Syncing public feeds...'
    elseif feedStatus.Git=='stale' or feedStatus.News=='stale' or feedStatus.More=='stale' then status='Offline / cached feeds'
    elseif feedStatus.Git=='missing' or feedStatus.News=='missing' or feedStatus.More=='missing' then status='Waiting for feed cache'
    else status=nil end
    text('Footer',status or '')
    text('Refresh',busy and 'Syncing' or 'Refresh')
    hide('Footer',not status); hide('Refresh',not status or busy)
    if status then
        pos('Footer',9,y,width-80,18); pos('Refresh',width-61,y,52,18)
        y=y+19
    end
    height=y+3
    local alpha=setting('BackgroundAlpha',0,0,255)
    pos('Background',0,0,width,height); opt('Background','SolidColor','0,0,0,'..alpha)
    refreshDisplay()
end
function Initialize()
    root=SKIN:GetVariable('@'); json=dofile(root..'Scripts\\Json.lua')
    selected=nil; menuOpen=false
    mode=SKIN:GetVariable('Layout','auto'):lower()
    if mode~='compact' and mode~='expanded' then mode='auto' end
    pages={Git=1,News=1,More=1}; counts={}; visible={}
    checkSeconds=setting('RefreshCheckSeconds',300,60,3600)
    busy=false; elapsed=0; refreshAt=0; noticeUntil=0; notice=nil
    loadWatch()
end
function Update()
    elapsed=elapsed+1
    if elapsed==1 then Refresh(false)
    elseif elapsed>=refreshAt and not busy then Refresh(false)
    elseif elapsed%5==0 or (notice and os.time()>=noticeUntil) then
        if notice and os.time()>=noticeUntil then notice=nil end
        render()
    end
    return 0
end
function Refresh(force)
    if busy then return end
    busy=true; refreshAt=elapsed+checkSeconds
    SKIN:Bang('!CommandMeasure',force and 'ForceCollector' or 'Collector','Run')
    render()
end
function OnFinish()
    busy=false; refreshAt=elapsed+checkSeconds; render()
end
function ToggleDropdown() menuOpen=not menuOpen; render() end
function Select(n)
    n=tonumber(n)
    if n==0 then selected=nil
    else
        local allowed=false
        for _,cat in ipairs(moreCategories) do if cat==n then allowed=true end end
        if not allowed then return end
        selected=n
    end
    pages.More=1; menuOpen=false; render()
end
function Page(slot,delta)
    if not pages[slot] then return end
    pages[slot]=math.max(1,math.min((counts[slot] or 1),pages[slot]+delta))
    render()
end
function Open(slot,i)
    local r=visible[slot] and visible[slot][i]
    if r and safe(r.url) then SKIN:Bang('["'..r.url..'"]') end
end
function ToggleSave(slot,i)
    local r=visible[slot] and visible[slot][i]; if not r then return end
    local index=watchIndex(r.url)
    if index then table.remove(watch,index) else
        if #watch>=250 then notice='Watchlist limit: 250'; noticeUntil=os.time()+4; render(); return end
        table.insert(watch,1,r)
    end
    if not saveWatch() then loadWatch(); notice='Could not save watchlist'
    else notice=index and 'Removed from watchlist' or 'Saved to watchlist' end
    noticeUntil=os.time()+4; render()
end
