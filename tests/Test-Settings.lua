local opts, bangs = {}, {}
local vars={['@']='tests/runtime/',Layout='auto',CompactWidth='380',BackgroundAlpha='0',RefreshTechNews='20',TechNews1='Ars Technica|https://example.com/feed'}
SKIN={
    GetVariable=function(_,key,default) return vars[key] or default end,
    SetOption=function(_,m,k,v) opts[m]=opts[m] or {}; opts[m][k]=v end,
    Bang=function(_,...) bangs[#bangs+1]={...} end
}
local function check(x,msg) assert(x,msg); print('PASS: '..msg) end
dofile('SIGNAL/@Resources/Scripts/SettingsPanel.lua')
Initialize(); Update()
check(opts.Label1.Text=='Layout' and opts.Value1.Text=='auto','settings panel loads')
Adjust(1,1); check(opts.Value1.Text=='compact','layout cycle')
Adjust(2,1); check(opts.Value2.Text=='400','width adjustment')
local found=false
for _,b in ipairs(bangs) do
    if b[1]=='!WriteKeyValue' and b[3]=='CompactWidth' and b[4]=='400' then found=true end
end
check(found,'settings written to shared config')
Tab(2); Adjust(1,-1); check(opts.Value1.Text=='0','opacity clamps at zero')
Adjust(1,1); check(opts.Value1.Text=='5','opacity adjusts')
Tab(3); Adjust(4,1); check(opts.Value4.Text=='25','refresh interval adjusts')
Tab(4); check(opts.Value1.Text=='Ars Technica' and opts.Plus1.Hidden=='1','source catalog is shown')
Apply()
found=false
for _,b in ipairs(bangs) do if b[1]=='!Refresh' and b[2]=='SIGNAL' then found=true end end
check(found,'apply refreshes the main skin only')
