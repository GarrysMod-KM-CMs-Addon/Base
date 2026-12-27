local CEntity = FindMetaTable "Entity"
local CEntity_GetTable = CEntity.GetTable

function ENT:EmitSentence( pSentence, MyTable )
	MyTable = MyTable || CEntity_GetTable( self )

	local pLast = MyTable.m_pLastSentence
	if pLast then
		local pNew = { pSentence = pSentence }
		local pHead = pLast.pNext
		pNew.pPrev = pLast
		pNew.pNext = pHead
		pLast.pNext = pNew
		pHead.pPrev = pNew
		MyTable.m_pLastSentence = pNew
	else
		pLast = { pSentence = pSentence }
		pLast.pPrev = pLast
		pLast.pNext = pLast
		MyTable.m_pLastSentence = pLast
	end
end

local CreateSound = CreateSound

ENT.m_flSpeechTime = 0
function ENT:HandleSentences( MyTable )
	MyTable = MyTable || CEntity_GetTable( self )

	if CurTime() <= MyTable.m_flSpeechTime then return end

	local pLast = MyTable.m_pLastSentence
	if !pLast then return end

	local pNext = MyTable.m_pNextSentence || pLast.pNext
	local pSentence = pNext.pSentence
	local sSound = pSentence.sSound

	local pSound = CreateSound( self, sSound )
	pSound:Play()
	MyTable.m_flSpeechTime = CurTime() + MyTable.GAME_flLastSoundDuration * ( pSentence.flMultiplier || .95 ) + ( pSentence.flDelay || 0 )

	if pNext.pNext == pNext then
		MyTable.m_pLastSentence = nil
		MyTable.m_pNextSentence = nil
		return
	end

	MyTable.m_pNextSentence = pNext.pNext

	pNext.pPrev.pNext = pNext.pNext
	pNext.pNext.pPrev = pNext.pPrev

	if pNext == pLast then MyTable.m_pLastSentence = pNext.pPrev end
end

function ENT:PrioritySentence( pSentence, MyTable )
	MyTable.m_pNextSentence = nil
	MyTable.m_flSpeechTime = 0
	MyTable.EmitSentence( self, pSentence, MyTable )
end
