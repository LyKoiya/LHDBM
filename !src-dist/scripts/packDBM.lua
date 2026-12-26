
package.path = package.path .. ';.\\!src-dist\\scripts\\?.lua'
local X = require('Base')
local buffRules = X.file2var('.\\!src-dist\\data\\buffRules.jx3dat')
local FILE = {}
local teamBuff = {}
for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
	FILE[szType] = {}
end

-- 检查表内相似键
---@param szTable TeamMonData 需要检查的表
---@param szType string 类型
---@param dwMapID integer | number? 地图ID
---@param dwID integer | string ID
---@param nLevel integer | string 等级
local function CheckSameData(szTable, szType, dwMapID, dwID, nLevel)
	if szTable[szType][dwMapID] then
		if dwMapID ~= -9 then
			for k, v in ipairs(szTable[szType][dwMapID]) do
				if type(dwID) == 'string' then
					if dwID == v.szContent and nLevel == v.szTarget then
						return k, v
					end
				else
					if dwID == v.dwID and (not v.bCheckLevel or nLevel == v.nLevel) then
						return k, v
					end
				end
			end
		end
	end
end

-- 合并数据表
local function tableMerge(tData)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if tData[szType] then
			FILE[szType] = FILE[szType] or {}
			for k, v in pairs(tData[szType]) do -- 数据类型
				FILE[szType][k] = FILE[szType][k] or {}
				for kk, vv in ipairs(v) do -- 地图ID
					local idx = CheckSameData(FILE, szType, k, vv.dwID or vv.szContent, vv.nLevel or vv.szTarget)
					if idx then
						FILE[szType][k][idx] = vv
					else
						table.insert(FILE[szType][k], vv)
					end
				end
			end
		end
	end
	return FILE
end

--- 将数组 src 追加到 dest 尾部
local function appendArray(dest, src)
    for _, v in ipairs(src) do
        dest[#dest + 1] = X.clone(v)
    end
end

--- 按规则把 B 写入 A
--- @param A table 目标表(会被修改)
--- @param B table 源表
--- @return table A
local function mergeInto(A, B)
    for k, v in pairs(B) do
        local av = A[k]

        -- A 中不存在 → 直接存入
        if av == nil then
            A[k] = v

        -- 双方都存在
        else
            local tv = type(v)
            local ta = type(av)

            if tv == "table" and ta == "table" then
                if X.isArray(v) and X.isArray(av) then
                    -- 都是数组 → 追加到 A 尾部
                    appendArray(av, v)
                else
                    -- 字典表 → 递归合并
                    mergeInto(av, v)
                end
            else
                -- 普通类型(string/number/boolean)或类型不一致 → 替换
                A[k] = v
            end
        end
    end
    return A
end

-- 追加数据表，若数据相同，不替换，只对数组追加
local function tableAppend(tData)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if tData[szType] then
			FILE[szType] = FILE[szType] or {}
			for k, v in pairs(tData[szType]) do -- 数据类型
				FILE[szType][k] = FILE[szType][k] or {}
				for kk, vv in ipairs(v) do -- 地图ID
					local idx = CheckSameData(FILE, szType, k, vv.dwID or vv.szContent, vv.nLevel or vv.szTarget)
					if idx then
						mergeInto(FILE[szType][k][idx], vv)
					else
						table.insert(FILE[szType][k], vv)
					end
				end
			end
		end
	end
	return FILE
end

-- 删重复数据表（取非重复数据）
local function tableXor(tData)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if tData[szType] then
			FILE[szType] = FILE[szType] or {}
			for k, v in pairs(tData[szType]) do -- 地图ID
				FILE[szType][k] = FILE[szType][k] or {}
				for kk, vv in X.ipairs_r(v) do -- 具体数据
					local idx = CheckSameData(FILE, szType, k, vv.dwID or vv.szContent, vv.nLevel or vv.szTarget)
					if idx then
						FILE[szType][k][idx] = nil
					end
				end
			end
		end
	end
	return FILE
end

-- 取重复数据表（删非重复数据）
local function tableAnd(tData)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if FILE[szType] then
			tData[szType] = tData[szType] or {}
			for k, v in pairs(FILE[szType]) do -- 地图ID
				FILE[szType][k] = FILE[szType][k] or {}
				for kk, vv in X.ipairs_r(v) do -- 具体数据
					if not CheckSameData(tData, szType, k, vv.dwID or vv.szContent, vv.nLevel or vv.szTarget) then
						FILE[szType][k][kk] = nil
					end
				end
			end
		end
	end
	return FILE
end

-- 合并表文件
function fileMerge(szFile)
	local tData, err = X.file2var(szFile)
	if tData then
		tableMerge(tData)
	else
		print('fileMerge fail:' .. szFile .. err)
	end
end

-- 合并表字符串
function strMerge(szStr)
	local tData = X.str2var(szStr)
	if tData then
		tableMerge(tData)
	end
end

-- 追加合并表
function fileAppend(szFile)
	local tData, err = X.file2var(szFile)
	if tData then
		tableAppend(tData)
	else
		print('fileAppend fail:' .. szFile .. err)
	end
end

-- 追加合并表字符串
function strAppend(szStr)
	local tData = X.str2var(szStr)
	if tData then
		tableAppend(tData)
	end
end

-- 合并一条原始数据
---@param tData table?
---@param szType string
---@param nMapID integer | number?
local function dataMerge(tData, szType, nMapID)
	local k, v
	if tData and szType and nMapID then
		FILE[szType] = FILE[szType] or {}
		k, v = CheckSameData(FILE, szType, nMapID, tData.dwID, tData.nLevel)

		if k then
			FILE[szType][nMapID][k] = tData
		else
			FILE[szType][nMapID] = FILE[szType][nMapID] or {}
			table.insert(FILE[szType][nMapID], tData)
		end
	end
end

-- 清理不必要的团队气劲面板，用于秘境地图阻断通用数据，可实现秘境地图关闭头顶染色
---@param tData BUFF 需要清理的表
local function cleanCataclysmBuff(tData)
	local retData = X.clone(tData)
	retData.nCount = nil
	if retData[1] then
		retData[1].bScreenHead = nil
	end
	if retData.aCataclysmBuff then
		for k, v in X.ipairs_r(retData.aCataclysmBuff) do
			if k == 1 and v then
				v.szStackOp = nil
				v.nStackNum = nil
				v.bScreenHead = nil
			else
				table.remove(retData.aCataclysmBuff, k)
			end
		end
		--[[
		for k = #retData.aCataclysmBuff, 2, -1 do
			table.remove(retData.aCataclysmBuff, k)
		end
		]]--
	end
	return retData
end

-- 团队气劲根据指令修改效果
---@param tData table 团队监控气劲数据，根据指令原表修改
---@param szRule string 一条指令
---@param tCMD table? 返回指令表，若表内指令相同会根据szRule参数覆盖更新
---@return table 返回指令表，若表内指令相同会根据szRule参数覆盖更新
local function buffRuleCMD(tData, szRule, tCMD)
	local aRule = X.strSplit(szRule, '/')
	local tRule = tCMD or {}
	tRule.tUnknown = tRule.tUnknown or {}
	for _, Rule in ipairs(aRule) do
		local k = X.strLeft(Rule, ' ')
		local v = X.strDelBothEnd(X.strRight(Rule, ' '), ' ')
		if k then
			if k == 'MapID' then
				tRule.MapID = X.str2var('{' .. v .. '}') or {}
			elseif k == 'szName' then
				tData.szName = v
				tRule.szName = tData.szName
			elseif k == 'nIcon' then
				tData.nIcon = tonumber(v)
				tRule.nIcon = tData.nIcon
			elseif k == 'nLevel' then
				tData.nLevel = tonumber(v)
				tRule.nLevel = tData.nLevel
			elseif k == 'nCount' then
				tData.nCount = tonumber(v)
				tRule.nCount = tData.nCount
			elseif k == 'nScrutinyType' then
				tData.nScrutinyType = tonumber(v)
				tRule.nScrutinyType = tData.nScrutinyType
			elseif k == 'disableCataclysmBuff' then
				tData.aCataclysmBuff = nil
				tRule.disableCataclysmBuff = true
			elseif k == 'disableTeamPanel' then
				tData.aCataclysmBuff = nil
				tData[1].bTeamPanel = false
				tData[1].bOnlySelfSrc = false
				tRule.disableTeamPanel = true
			elseif k == 'bCenterAlarm1' then
				tData[1].bCenterAlarm = true
				tRule.bCenterAlarm1 = true
			elseif k == 'bCenterAlarm2' then
				tData[2].bCenterAlarm = true
				tRule.bCenterAlarm2 = true
			elseif k == 'bPartyBuffList1' then
				tData[1].bPartyBuffList = true
				tRule.bPartyBuffList1 = true
			elseif k == 'bBuffList1' then
				tData[1].bBuffList = true
				tRule.bBuffList1 = true
			elseif k == 'szVoice1' then
				tData[1].szVoice = v
				tRule.szVoice1 = tData[1].szVoice
			elseif k == 'szVoice2' then
				tData[2].szVoice = v
				tRule.szVoice2 = tData[2].szVoice
			elseif k == 'bVoiceSelfOnly1' then
				tData[1].bVoiceSelfOnly = true
				tRule.bVoiceSelfOnly1 = true
			elseif k == 'bVoiceSelfOnly2' then
				tData[2].bVoiceSelfOnly = true
				tRule.bVoiceSelfOnly2 = true
			elseif k == 'bTeamChannel1' then
				tData[1].bTeamChannel = true
				tRule.bTeamChannel1 = true
			elseif k == 'bTeamChannel2' then
				tData[2].bTeamChannel = true
				tRule.bTeamChannel2 = true
			elseif k == 'bWhisperChannel1' then
				tData[1].bWhisperChannel = true
				tRule.bWhisperChannel1 = true
			elseif k == 'bWhisperChannel2' then
				tData[2].bWhisperChannel = true
				tRule.bWhisperChannel2 = true
			elseif k == 'bTeamPanel1' then
				tData[1].bTeamPanel = true
				tRule.bTeamPanel1 = true
				if tonumber(v) >= 1 then
					tData[1].bOnlySelfSrc = true
					tRule.bOnlySelfSrc1 = true
				else
					tData[1].bOnlySelfSrc = false
					tRule.bOnlySelfSrc1 = false
				end
			elseif k == 'bFullScreen1' then
				tData[1].bFullScreen = true
				tRule.bFullScreen1 = true
			elseif k == 'col' then
				local aCol = X.str2var('{' .. v .. '}')
				if #aCol >= 3 then
					tData.col = aCol
					tRule.col = X.clone(aCol)
				end
			elseif k == 'tKungFu' then
				local aKungFu = X.str2var('{' .. v .. '}')
				if aKungFu then
					tData.tKungFu = aKungFu
					tRule.tKungFu = X.clone(aKungFu)
				end
			elseif k == 'tMark' then
				local aMark = X.str2var('{' .. v .. '}')
				if #aMark >= 1 then
					tData.tMark = aMark
					tRule.tMark = X.clone(aMark)
				end
			elseif k == 'bScreenHead1' then
				tData[1].bScreenHead = true
				tRule.bScreenHead1 = true
			elseif k == 'bVoiceOfficial1' then
				tData[1].bVoiceOfficial = true
				tRule.bVoiceOfficial1 = true
			elseif k == 'bVoiceOfficial2' then
				tData[2].bVoiceOfficial = true
				tRule.bVoiceOfficial2 = true
			elseif k == 'reservedEx' then
				local tReservedEx = X.str2var('{' .. v .. '}')
				
				if tReservedEx then
					tRule.reservedEx = X.clone(tReservedEx)
					for kk, vv in pairs(tReservedEx) do
						tData[kk] = vv
					end
				end
			elseif k == 'shield' then
				tRule.shield = true -- 指定气劲在秘境地图不开启头顶染色，该指令只在气劲开启头顶警报功能且生效地图包含id为-1通用地图时有效
			elseif k == 'Reshield' then
				tRule.Reshield = true -- 若该气劲在秘境地图屏蔽了头顶警报功能，则取消屏蔽，在秘境地图仍允许头顶染色
			else
				tRule.tUnknown[k] = v -- 异常指令也记录一下，方便调试可能输入错误的指令
			end
		end
	end
	return tRule
end

-- 插入团队监控数据表，通过调用buffRuleCMD处理指令效果，将处理后的数据合并到数据表里面
---@param tData BUFF 团队监控气劲数据，根据指令原表修改
---@param szRule string 一条指令
---@param bCanCancel boolean 是否可以取消
local function buffRule(tData, szRule, bCanCancel)
	tData[1] = tData[1] or {}
	tData[2] = tData[2] or {}
	local tCmd = {}

	-- 先自定义气劲规则字典指令处理，再表格指令处理
	if buffRules[tData.dwID] then
		tCmd = buffRuleCMD(tData, buffRules[tData.dwID], tCmd)
	end
	tCmd = buffRuleCMD(tData, szRule, tCmd)

	for _, v in pairs(tCmd.MapID) do
		dataMerge(tData, bCanCancel and 'BUFF' or 'DEBUFF', tonumber(v))
		if v == -1 and (tData[1].bScreenHead or (tData.aCataclysmBuff and tData.aCataclysmBuff[1] and tData.aCataclysmBuff[1].bScreenHead)) then -- 通用地图且开启头顶警报，需要考虑秘境地图屏蔽头顶染色
			if bCanCancel then
				-- 有利气劲，默认屏蔽, 但是Reshield强制不屏蔽
				if not tCmd.Reshield then
					dataMerge(cleanCataclysmBuff(tData), 'BUFF', -3)
				end
			else
				-- 不利气劲，默认不屏蔽，但是shield强制屏蔽
				if tCmd.shield then
					dataMerge(cleanCataclysmBuff(tData), 'DEBUFF', -3)
				end
			end
		end
	end
end

-- 团队气劲面板数据转一行，非官方解析，自定义解析方案
local function EncodeBuffRuleLH(tTeamBuff)
	local aTeamBuff = {}
	if tTeamBuff.dwID or tTeamBuff.szName then
		
		table.insert(aTeamBuff, tTeamBuff.dwID or tTeamBuff.szName)
		if tTeamBuff.nLevel then
			table.insert(aTeamBuff,'|lv' .. tTeamBuff.nLevel)
		end
		if tTeamBuff.nStackNum then
			table.insert(aTeamBuff, '|sn' .. (tTeamBuff.szStackOp or '>=') .. tTeamBuff.nStackNum)
		end
		if tTeamBuff.bOnlyMe then
			table.insert(aTeamBuff,'|' .. tTeamBuff.bOnlyMe)
		end
		if tTeamBuff.bOnlyMine then
			table.insert(aTeamBuff,'|' .. tTeamBuff.bOnlyMine)
		end
		if tTeamBuff.col then
			table.insert(aTeamBuff,',['.. tTeamBuff.col .. ']')
		end
		if tTeamBuff.szReminder then
			table.insert(aTeamBuff,',('.. tTeamBuff.szReminder .. ')')
		end
		if tTeamBuff.nPriority then
			table.insert(aTeamBuff,',#' .. tTeamBuff.nPriority)
		end
		if tTeamBuff.bAttention then
			table.insert(aTeamBuff,',!!')
		end
		if tTeamBuff.bCaution then
			table.insert(aTeamBuff,',!!!')
		end
		if tTeamBuff.bScreenHead then
			if tTeamBuff.colScreenHead then
				table.insert(aTeamBuff,',!!!!|[' .. tTeamBuff.colScreenHead .. ']')
			else
				table.insert(aTeamBuff,',!!!!')
			end
		end
		if tTeamBuff.bDelete or tTeamBuff.disableTeamPanel or tTeamBuff.disableCataclysmBuff then
			table.insert(aTeamBuff,',-')
		end
		return table.concat(aTeamBuff)
	end
end

-- 官方写法，解析团队面板规则，表转一行字符串
local function EncodeBuffRule(v, bNoBasic)
	local a = {}
	if not bNoBasic then
		table.insert(a, v.dwID or v.szName)
		if v.nLevel then
			table.insert(a, 'lv' .. v.nLevel)
		end
	end
	if v.nStackNum then
		table.insert(a, 'sn' .. (v.szStackOp or '>=') .. v.nStackNum)
	end
	if v.bOnlyMe then
		table.insert(a, 'me')
	end
	if v.bOnlyMine or v.bOnlySelf or v.bSelf then
		table.insert(a, 'mine')
	end
	a = { table.concat(a, '|') }

	if v.col then
		local cols = { v.col }
		if v.nColAlpha and v.col:sub(1, 1) ~= '#' then
			table.insert(cols, v.nColAlpha)
		end
		table.insert(a, '[' .. table.concat(cols, '|') .. ']')
	end
	if not X.IsEmpty(v.szReminder) then
		table.insert(a, '(' .. v.szReminder .. ')')
	end
	if v.nPriority then
		table.insert(a, '#' .. v.nPriority)
	end
	if v.bAttention then
		table.insert(a, '!!')
	end
	if v.bCaution then
		table.insert(a, '!!!')
	end
	if v.bScreenHead then
		if v.colScreenHead then
			table.insert(a, '!!!!|[' .. v.colScreenHead .. ']')
		else
			table.insert(a, '!!!!')
		end
	end
	if v.bDelete or v.disableTeamPanel or v.disableCataclysmBuff then
		table.insert(a, '-')
	end
	return table.concat(a, ',')
end

-- 官方写法，团队面板txt解析一行数据
local function DecodeBuffRule(line)
	line = X.TrimString(line)
	if line ~= '' then
		local tab = {}
		local vals = X.strSplit(line, ',')
		for i, val in ipairs(vals) do
			if i == 1 then
				local vs = X.strSplit(val, '|')
				for j, v in ipairs(vs) do
					v = X.TrimString(v)
					if v ~= '' then
						if j == 1 then
							tab.dwID = tonumber(v)
							if not tab.dwID then
								tab.szName = v
							end
						elseif v == 'self' or v == 'mine' then
							tab.bOnlyMine = true
						elseif v:sub(1, 2) == 'lv' then
							tab.nLevel = tonumber((v:sub(3)))
						elseif v:sub(1, 2) == 'sn' then
							if tonumber(v:sub(4, 4)) then
								tab.szStackOp = v:sub(3, 3)
								tab.nStackNum = tonumber((v:sub(4)))
							else
								tab.szStackOp = v:sub(3, 4)
								tab.nStackNum = tonumber((v:sub(5)))
							end
						end
					end
				end
			elseif val == '!!' then
				tab.bAttention = true
			elseif val == '!!!' then
				tab.bCaution = true
			elseif val == '!!!!' or val:sub(1, 5) == '!!!!|' then
				tab.bScreenHead = true
				local vs = X.strSplit(val, '|')
				for _, v in ipairs(vs) do
					if v:sub(1, 1) == '[' and v:sub(-1, -1) == ']' then
						tab.colScreenHead = v:sub(2, -2)
					end
				end
			elseif val == '-' then
				tab.bDelete = true
			elseif val:sub(1, 1) == '#' then
				tab.nPriority = tonumber((val:sub(2)))
			elseif val:sub(1, 1) == '[' and val:sub(-1, -1) == ']' then
				val = val:sub(2, -2)
				if val:sub(1, 1) == '#' then
					tab.col = val
				else
					local vs = X.strSplit(val, '|')
					tab.col = vs[1]
					tab.nColAlpha = vs[2] and tonumber(vs[2])
				end
			elseif val:sub(1, 1) == '(' and val:sub(-1, -1) == ')' then
				tab.szReminder = val:sub(2, -2)
			end
		end
		if tab.dwID or tab.szName then
			return tab
		end
	end
end

-- 团队气劲面板文档转传入DBM
function teamBufftxt2DBM(szFilePath)
	FILE.Cataclysm = FILE.Cataclysm or {}
	local str = X.ReadFile(szFilePath)
	if str then
		for k, v in ipairs(X.strSplit(str, '\n')) do
			local tData = DecodeBuffRule(v)
			if tData then
				local key = tData.dwID or tData.szName
				FILE.Cataclysm[key] = tData
			end
		end
	end
end

-- 团队气劲转文本文档
local function teamBuff2str(aLine)

	local tTeamBuff = {}
	if aLine[3] ~= '' then
		local szTitle = string.sub(aLine[3],1,2)
		
		if szTitle == '==' or szTitle == '——' then
			table.insert(teamBuff, aLine[3])
			return aLine[3]
		else
			tTeamBuff.szName = aLine[3]
		end
	end
	if aLine[2] ~= '' then
		tTeamBuff.dwID = X.tonumberStr(aLine[2])
	end

	if aLine[4]:sub(1, 2) == 'lv' then
		tTeamBuff.nLevel = aLine[4]:sub(3, -1)
	end
	
	if aLine[5]:sub(1, 2) == 'sn' then
		if tonumber(aLine[5]:sub(4, 4)) then
			tTeamBuff.szStackOp = aLine[5]:sub(3, 3)
			tTeamBuff.nStackNum = tonumber((aLine[5]:sub(4)))
		else
			tTeamBuff.szStackOp = aLine[5]:sub(3, 4)
			tTeamBuff.nStackNum = tonumber((aLine[5]:sub(5)))
		end
	end
	if aLine[6] == 'mine' then
		tTeamBuff.bOnlyMine = aLine[6]
	end

	if aLine[7] == 'me' then
		tTeamBuff.bOnlyMe = aLine[7]
	end
	if aLine[8] ~= '' then
		tTeamBuff.szReminder = aLine[8]
	end
	if aLine[9] ~= '' then
		tTeamBuff.nPriority = X.tonumberStr(aLine[9])
	end
	if aLine[10] == '!!' then
		tTeamBuff.bAttention = true
	end
	if aLine[11] == '!!!' then
		tTeamBuff.bCaution = true
	end
	if aLine[12] == '!!!!' then
		tTeamBuff.bScreenHead = true
	end
	if aLine[13]:sub(1, 2) == '[#' then
		tTeamBuff.col = X.strMid(aLine[13], '[', ']')
	end
	if aLine[14]:sub(1, 2) == '[#' then
		tTeamBuff.colScreenHead = X.strMid(aLine[14], '[', ']')
	end
	if aLine[16] == '-' then
		tTeamBuff.bDelete = true
	end
	if aLine[17] then
		if string.find(aLine[17], '\disableTeamPanel', 1, true) then
			tTeamBuff.disableTeamPanel = true
		end
		if string.find(aLine[17], '\disableCataclysmBuff', 1, true) then
			tTeamBuff.disableCataclysmBuff = true
		end
	end
	local str = EncodeBuffRule(tTeamBuff, false)
	table.insert(teamBuff, str)
	return str

	-- 122|lv2|sn>=2|me|mine,[#DF7F3FC1],(备注),#99,!!,!!!,!!!!|[#DFFF1F],-
end

-- 解析一行团队气劲面板数据并转为团队监控数据
---@param szLine string 一行团队气劲面板数据
---@return BUFF? 转换后的团队监控数据表，若不符合规则返回nil
function decodeBuff(szLine)
	if not szLine then
		return
	end
	local aline = X.strSplit(szLine, '\t')
	if not aline then
		return
	end
	if #aline < 18 or aline[16] == '-' or aline[2] == '' or (tonumber(aline[2]) or 0) <= 0 then
		teamBuff2str(aline)
		return
	end
	teamBuff2str(aline)
	local tData = {}
	tData.dwID = X.tointeger(aline[2]) or -1
	if tData.dwID == -1 then
		return
	end
	tData[1] = {}
	tData[2] = {}
	---@type CataclysmBuff[]
	tData.aCataclysmBuff = {}
	tData.aCataclysmBuff[1] = {}
	tData[1].bTeamPanel = true
	tData.szNote = tostring(aline[3])
	if aline[4]:sub(1, 2) == 'lv' then
		tData.nLevel = X.tointeger(aline[4]:sub(3)) or 1
		tData.bCheckLevel = true
	else
		tData.nLevel = 1
	end
	if aline[6] == 'mine' then
		tData.aCataclysmBuff[1].bOnlyMine = true
		tData[1].bOnlySelfSrc = true
	end
	if aline[7] == 'me' then
		tData.aCataclysmBuff[1].bOnlyMe = true
		tData.nScrutinyType = 1
	end
	if aline[8] ~= '' then
		tData.aCataclysmBuff[1].szReminder = X.strLeft(aline[8], ' ') or string.sub(aline[8], 1, 2)
	end
	if aline[9] ~= '' and tonumber(aline[9]) >= 0 then
		tData.aCataclysmBuff[1].nPriority = X.tointeger(aline[9])
	end
	if aline[10] == '!!' then
		tData.aCataclysmBuff[1].bAttention = true
	end
	if aline[11] == '!!!' then
		tData.aCataclysmBuff[1].bCaution = true
	end
	if aline[12] == '!!!!' then
		tData.aCataclysmBuff[1].bScreenHead = true
		tData[1].bScreenHead = true
	end

	if aline[13]:sub(1, 2) == '[#' then
		tData.aCataclysmBuff[1].col = X.strMid(aline[13], '[', ']') or ''
		if tData.aCataclysmBuff[1].col:len() == 7 then
			tData.aCataclysmBuff[1].col = tData.aCataclysmBuff[1].col .. 'FF'
		end
		if tData.aCataclysmBuff[1].col:len() >= 9 then
			tData.col = tData.col or {}
			tData.col[1] = tonumber(tData.aCataclysmBuff[1].col:sub(2, 3), 16)
			tData.col[2] = tonumber(tData.aCataclysmBuff[1].col:sub(4, 5), 16)
			tData.col[3] = tonumber(tData.aCataclysmBuff[1].col:sub(6, 7), 16)
			tData.aCataclysmBuff[1].nColAlpha = tonumber(tData.aCataclysmBuff[1].col:sub(8, 9), 16)
		end
	end
	if aline[14]:sub(1, 2) == '[#' and tData[1].bScreenHead then -- 处理头顶颜色，头顶警报开启再提取颜色
		tData.aCataclysmBuff[1].colScreenHead = X.strMid(aline[14], '[', ']') or ''
		-- 如果存在头顶染色颜色，覆盖气劲通用颜色
		if tData.aCataclysmBuff[1].colScreenHead:len() >= 7 then
			tData.col = tData.col or {}
			tData.col[1] = tonumber(tData.aCataclysmBuff[1].colScreenHead:sub(2, 3), 16)
			tData.col[2] = tonumber(tData.aCataclysmBuff[1].colScreenHead:sub(4, 5), 16)
			tData.col[3] = tonumber(tData.aCataclysmBuff[1].colScreenHead:sub(6, 7), 16)
		end
	end
	-- 处理团队气劲面板数据
	if aline[5]:sub(1, 2) == 'sn' then
		local szStackOp 
		local nStackNum
		if tonumber(aline[5]:sub(4, 4)) then
			szStackOp = aline[5]:sub(3, 3)
			nStackNum = tonumber((aline[5]:sub(4)))
		else
			szStackOp = aline[5]:sub(3, 4)
			nStackNum = tonumber((aline[5]:sub(5)))
		end
		tData.aCataclysmBuff[1].szStackOp = szStackOp
		tData.aCataclysmBuff[1].nStackNum = nStackNum
		if szStackOp == '>=' then
			tData.nCount = X.tointeger(nStackNum)
			if nStackNum > 1 and (tData.aCataclysmBuff[1].bScreenHead or tData.aCataclysmBuff[1].bAttention or tData.aCataclysmBuff[1].bCaution) then
				tData.aCataclysmBuff[2] = X.clone(tData.aCataclysmBuff[1]) or {}
				tData.aCataclysmBuff[2].szStackOp = '>='
				tData.aCataclysmBuff[2].nStackNum = 1
				tData.aCataclysmBuff[2].nPriority = tData.aCataclysmBuff[2].nPriority and X.tointeger(tData.aCataclysmBuff[2].nPriority + 1) or nil
				tData.aCataclysmBuff[2].bScreenHead = nil
				tData.aCataclysmBuff[2].bAttention = nil
				tData.aCataclysmBuff[2].bCaution = nil
				tData.aCataclysmBuff[2].colScreenHead = nil
			end
		elseif szStackOp == '>' then
			tData.nCount = nStackNum and X.tointeger(nStackNum + 1) or nil
			if tData.aCataclysmBuff[1].bScreenHead or tData.aCataclysmBuff[1].bAttention or tData.aCataclysmBuff[1].bCaution then
				tData.aCataclysmBuff[2] = X.clone(tData.aCataclysmBuff[1]) or {}
				tData.aCataclysmBuff[2].szStackOp = '>='
				tData.aCataclysmBuff[2].nStackNum = 1
				tData.aCataclysmBuff[2].nPriority = tData.aCataclysmBuff[2].nPriority and X.tointeger(tData.aCataclysmBuff[2].nPriority + 1) or nil
				tData.aCataclysmBuff[2].bScreenHead = nil
				tData.aCataclysmBuff[2].bAttention = nil
				tData.aCataclysmBuff[2].bCaution = nil
				tData.aCataclysmBuff[2].colScreenHead = nil
			end
		end
	end
	buffRule(tData, aline[17], string.lower(X.strTrim(aline[15])) == 'true')
end
-- 2	631	握针			mine		握 奶花技能握针hot	6				[#00EE00]		TRUE		/MapID -1 /nScrutinyType 2

--[[decodeBuff(
	'1688	31374	傀儡在场标记（未附身）				me	主 傀儡在场标记（未附身）	11				[#FFFF00]		FALSE		/MapID -1 /szName 伶影 /nIcon 24866 /nScrutinyType 1 /bBuffList1 /tKungFu ["SKILL#10821"]=true, /disableTeamPanel'
)
]]--

-- 递归清除为空数据
---@param tData table 需要清理的表
---@return table? 清理后的表，若为空返回nil
local function clearNil(tData)
	for k, v in pairs(tData) do -- 遍历数据判断是否有空表
		if X.isEmptyTable(v) then
			tData[k] = nil
		elseif not v then
			tData[k] = nil
		elseif v == '' then
			tData[k] = nil
		elseif type(v) == 'table' and k ~= 'tMark' and k ~= 'aFocus' and k ~= 'aCataclysmBuff' then
			tData[k] = clearNil(v)
		end
	end
	if X.isEmptyTable(tData) then
		return nil
	end
	return tData
end

-- 打包前清除无效数据，极致缩减体积
---@param tData TeamMonData 需要清理的茗伊团队监控数据表
---@param bDelNote boolean 是否删除备注
---@param bDelFocus boolean 是否删除焦点列表
---@param bDelCataclysmBuff boolean 是否删除团队气劲面板
---@return TeamMonData 返回清理后的茗伊团队监控数据表
local function clearInvalidData(tData, bDelNote, bDelFocus, bDelCataclysmBuff)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if tData[szType] then
			tData[szType][-9] = nil -- 清除回收站数据
			for k, v in pairs(tData[szType]) do -- 遍历类型获取地图ID
				if X.isEmptyTable(tData[szType][k]) then
					tData[szType][k] = nil -- 当前地图无数据则清除
				end
				for kk, vv in X.ipairs_r(v) do -- 遍历地图获取数据下标
					if bDelNote then -- 删除备注
						if szType == 'TALK' then -- 若无中央警报和头顶警报，szNote无效，可删除
							if vv[14] and not vv[14].bCenterAlarm and not vv[14].bScreenHead then
								-- vv.szNote = nil
							end
						elseif szType == 'CHAT' then
							if vv[20] and not vv[20].bCenterAlarm and not vv[20].bScreenHead then
								-- vv.szNote = nil
							end
						else
							vv.szNote = nil
						end
					end
					if vv.tMark then -- 处理动态标记
						local bDelMark = true
						for kkk, vvv in ipairs(vv.tMark) do
							if vvv then
								bDelMark = false
								break
							end
						end
						if bDelMark then
							vv.tMark = nil
						end
					end
					if bDelFocus and vv.aFocus then -- 处理焦点列表
						local aFocus = vv.aFocus
						for kkk, tFocus in ipairs(aFocus) do
							tFocus.tType = nil
							if tFocus.dwMapID == -1 then
								tFocus.dwMapID = nil
							end
							if tFocus.szDisplay == '' then
								tFocus.szDisplay = nil
							end
							if tFocus.nMaxDistance == 0 then
								tFocus.nMaxDistance = nil
							end
							if tFocus.tRelation then
								if tFocus.tRelation.bAll == true then
									tFocus.tRelation = nil
								end
							end
							if tFocus.tLife then
								if tFocus.tLife.bEnable == false then
									tFocus.tLife = nil
								end
							end
						end
						if X.isEmptyTable(aFocus) then
							vv.aFocus = nil
						end
					end
					if bDelCataclysmBuff and vv.aCataclysmBuff then -- 处理团队气劲面板
						local aCataclysmBuff = vv.aCataclysmBuff
						for kkk, tCataclysmBuff in ipairs(aCataclysmBuff) do
							if not tCataclysmBuff.bScreenHead then-- 头顶染色未开启，头顶染色颜色无意义可清除
								tCataclysmBuff.colScreenHead = nil
							end
							clearNil(tCataclysmBuff)
						end
					end
					local tRet = clearNil(vv)
					if tRet then
						v[kk] = tRet
					else
						table.remove(v, kk)
					end
				end
			end
		end
	end
	return tData
end

-- 反转数据顺序
local function tableReverse(tData)
	for _, szType in ipairs(X.MY_TM_TYPE_LIST) do
		if tData[szType] then
			for k, _ in pairs(tData[szType]) do -- 遍历类型获取地图ID
				X.arrayReverse(tData[szType][k])
			end
		end
	end
	return tData
end

-- 保存FILE表，序列化有序，可缩进
function fileSave(szSavePath, nMaxLevel, bClear, bReverse)
	if bClear then
		clearInvalidData(FILE, true, true, true)
	end
	if bReverse then
		tableReverse(FILE)
	end
	X.refreshTimeStamp(FILE)
	local str = 'return ' .. X.var2str(FILE, '\t', 0, nMaxLevel or 3)
	X.WriteFile(szSavePath, str)
	return str
end

-- 清除FILE表
function fileClear()
	FILE = {}
end

-- 保存teamBuff为txt
function teamBuffSave(szSavePath)
	local str = table.concat(teamBuff, '\n')
	X.WriteFile(szSavePath, str)
end

-- 清除teamBuff
function teamBuffClear()
	teamBuff = {}
end
print('[Done] PackDBM initialized')
