-- Minimal JSON support for the normalized local feed documents (Lua 5.1+).
local M = {}
local function utf8char(n)
    if n < 128 then return string.char(n)
    elseif n < 2048 then return string.char(192+math.floor(n/64),128+n%64)
    elseif n < 65536 then return string.char(224+math.floor(n/4096),128+math.floor(n/64)%64,128+n%64)
    else return string.char(240+math.floor(n/262144),128+math.floor(n/4096)%64,128+math.floor(n/64)%64,128+n%64) end
end
function M.decode(s)
    local p = 1
    if s:sub(1,3) == '\239\187\191' then p=4 end
    local function ws() local _,e=s:find('^%s*',p); p=(e or p-1)+1 end
    local function fail() error('Invalid JSON at byte '..p) end
    local function str()
        p=p+1; local out={}
        while p<=#s do
            local c=s:sub(p,p); p=p+1
            if c=='"' then return table.concat(out) end
            if c=='\\' then
                c=s:sub(p,p); p=p+1
                local map={['"']='"',['\\']='\\',['/']='/',b='\b',f='\f',n='\n',r='\r',t='\t'}
                if c=='u' then
                    local n=tonumber(s:sub(p,p+3),16); if not n then fail() end; p=p+4
                    if n>=0xD800 and n<=0xDBFF and s:sub(p,p+1)=='\\u' then
                        local low=tonumber(s:sub(p+2,p+5),16)
                        if low and low>=0xDC00 and low<=0xDFFF then n=0x10000+(n-0xD800)*1024+(low-0xDC00); p=p+6 end
                    end
                    if n>=0xD800 and n<=0xDFFF then n=0xFFFD end
                    out[#out+1]=utf8char(n)
                elseif map[c] then out[#out+1]=map[c] else fail() end
            else out[#out+1]=c end
        end
        fail()
    end
    local value
    function value()
        ws(); local c=s:sub(p,p)
        if c=='"' then return str()
        elseif c=='{' or c=='[' then
            local object=c=='{'; local close=object and '}' or ']'; local t={}; p=p+1; ws()
            if s:sub(p,p)==close then p=p+1; return t end
            while true do
                ws()
                if object then
                    if s:sub(p,p)~='"' then fail() end
                    local k=str(); ws(); if s:sub(p,p)~=':' then fail() end; p=p+1; t[k]=value()
                else t[#t+1]=value() end
                ws(); c=s:sub(p,p); p=p+1
                if c==close then return t elseif c~=',' then fail() end
            end
        elseif s:sub(p,p+3)=='true' then p=p+4; return true
        elseif s:sub(p,p+4)=='false' then p=p+5; return false
        elseif s:sub(p,p+3)=='null' then p=p+4; return nil
        else
            local a,b=s:find('^-?%d+%.?%d*[eE]?[+-]?%d*',p)
            if not a then fail() end
            local n=tonumber(s:sub(a,b)); if not n then fail() end; p=b+1; return n
        end
    end
    local t=value(); ws(); if p<=#s then fail() end; return t
end
local function quote(s)
    return '"'..tostring(s or ''):gsub('[%z\1-\31\\"]',function(c)
        if c=='"' or c=='\\' then return '\\'..c end
        return string.format('\\u%04x',c:byte())
    end)..'"'
end
function M.encodeItems(items)
    local out={}
    for _,v in ipairs(items) do
        local fields={}
        for _,k in ipairs({'title','url','source','detail','published'}) do fields[#fields+1]=quote(k)..':'..quote(v[k]) end
        out[#out+1]='{'..table.concat(fields,',')..'}'
    end
    return '{"items":['..table.concat(out,',')..']}'
end
return M
