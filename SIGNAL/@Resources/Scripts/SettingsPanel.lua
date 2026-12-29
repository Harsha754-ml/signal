-- Native settings panel for the SIGNAL root configuration.
local sections={
    {
        {'Layout','Layout','enum',{'auto','compact','expanded'}},
        {'CompactWidth','Compact width','num',300,900,20,380},
        {'ExpandedWidth','Expanded width','num',300,900,20,420},
        {'CompactRows','Compact rows / feed','num',1,6,1,2},
        {'ExpandedRows','Expanded rows / feed','num',1,6,1,3},
        {'MoreRows','Additional feed rows','num',1,6,1,3},
        {'AutoMinHeight','Auto min. screen height','num',400,3000,50,800},
        {'AutoMinWidth','Auto min. screen width','num',400,5000,50,1000}
    },
    {
        {'BackgroundAlpha','Feed background opacity','num',0,255,5,0},
        {'FontFace','Font family','enum',{'Segoe UI','Calibri','Arial','Bahnschrift','Consolas'}},
        {'ItemFontSize','Item title size','num',8,18,1,10},
        {'DetailFontSize','Metadata size','num',7,14,1,8},
        {'HeadingFontSize','Section heading size','num',9,18,1,11},
        {'TextColor','Primary text','enum',{'245,245,245,255','255,255,255,255','180,180,180,255','25,25,25,255'}},
        {'DetailColor','Secondary text','enum',{'185,185,185,220','155,155,155,220','125,125,125,255','60,60,60,255'}},
        {'DividerColor','Divider color','enum',{'255,255,255,30','255,255,255,55','128,128,128,90','0,0,0,65'}},
        {'ShowSaveButtons','Show save buttons','enum',{'0','1'}}
    },
    {
        {'RefreshCheckSeconds','Check every (seconds)','num',60,3600,60,300},
        {'RefreshGitHubTrending','GitHub (minutes)','num',5,1440,5,60},
        {'RefreshTrendingDevelopers','Developers (minutes)','num',5,1440,5,60},
        {'RefreshTechNews','Tech News (minutes)','num',5,1440,5,20},
        {'RefreshAiMl','AI / ML (minutes)','num',5,1440,5,30},
        {'RefreshSoftwareReleases','Releases (minutes)','num',5,1440,5,120},
        {'RefreshHackerNews','Hacker News (minutes)','num',5,1440,5,30},
        {'RefreshDevArticles','DEV (minutes)','num',5,1440,5,45},
        {'RefreshProjectDiscovery','Discovery (minutes)','num',5,1440,5,60}
    },
    {
        {'TechNews1','Tech News 1','source'}, {'TechNews2','Tech News 2','source'},
        {'AiMl1','AI / ML 1','source'}, {'AiMl2','AI / ML 2','source'}, {'AiMl3','AI / ML 3','source'},
        {'Release1','Release 1','source'}, {'Release2','Release 2','source'}, {'Release3','Release 3','source'},
        {'Release4','Release 4','source'}, {'Release5','Release 5','source'}, {'Release6','Release 6','source'}
    }
}
local current,config,values
local function set(m,k,v) SKIN:SetOption(m,k,tostring(v)) end
local function show(m,b) set(m,'Hidden',b and 0 or 1) end
local function text(m,v) set(m,'Text',v) end
local function refresh() SKIN:Bang('!UpdateMeter','*'); SKIN:Bang('!Redraw') end
local function draw()
    local entries=sections[current]
    for i=1,4 do set('Tab'..i,'FontColor',i==current and '255,255,255,255' or '155,155,155,255') end
    for i=1,11 do
        local e=entries[i]
        for _,p in ipairs({'Label','Value','Minus','Plus'}) do show(p..i,e~=nil) end
        if e then
            local value=values[e[1]] or ''
            text('Label'..i,e[2])
            if e[3]=='source' then
                text('Value'..i,value:match('^([^|]+)') or 'Not configured')
                show('Minus'..i,false); show('Plus'..i,false)
            else
                text('Value'..i,value)
            end
        end
    end
    text('Hint',current==4 and 'Edit config to add, remove or change source URLs.' or 'Use - / + to change values, then Apply.')
    refresh()
end
function Initialize()
    config=SKIN:GetVariable('@')..'Config\\Settings.ini'
    values={}; current=1
    for _,entries in ipairs(sections) do
        for _,e in ipairs(entries) do
            local default=e[3]=='num' and tostring(e[7]) or (e[3]=='enum' and e[4][1] or '')
            values[e[1]]=SKIN:GetVariable(e[1],default)
        end
    end
end
function Update() draw(); return 0 end
function Tab(n) if sections[n] then current=n; draw() end end
function Adjust(i,delta)
    local e=sections[current][i]
    if not e or e[3]=='source' then return end
    local value=values[e[1]]
    if e[3]=='num' then
        value=tostring(math.max(e[4],math.min(e[5],(tonumber(value) or e[7])+delta*e[6])))
    else
        local index=1
        for j,v in ipairs(e[4]) do if v==value then index=j; break end end
        value=e[4][((index-1+delta)%#e[4])+1]
    end
    values[e[1]]=value
    SKIN:Bang('!WriteKeyValue','Variables',e[1],value,config)
    draw()
end
function Apply()
    SKIN:Bang('!Refresh','SIGNAL')
    text('Hint','Settings applied to the main feed.'); refresh()
end

