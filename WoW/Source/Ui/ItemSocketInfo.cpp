#include "ItemSocketInfo.h"
#include "WoW/Source/DB/DBClient/DBClient.h"
#include "WoW/Source/DB/Rec/GemPropertiesRec.h"
#include "WoW/Source/Object/ItemStats.h"
#include <algorithm>
#include <iterator>
#include "Engine/Source/Base/CDataStore.h"
#include "WoW/Source/Net/Types.h"
#include "WoW/Source/WowSvcs/WowSvcsClient/ClientServices.h"
#include "WoW/Source/Ui/GameUI.h"
#include "WoW/Source/Ui/Types.h"
#include "Engine/Source/FrameScript/FrameScript.h"
#include "WoW/Source/ObjectMgrClient/ObjectMgrClient.h"
#include "WoW/Source/Object/ObjectClient/Item_C.h"
#include "WoW/Source/DB/DBClient/DBCacheInstances.h"
#include "WoW/Source/Object/ObjectClient/Player_C.h"

// STATIC: 0x00C20FC8
WOWGUID CGItemSocketInfo::m_gemItems[3];

// STATIC: 0x00C20FE0
WOWGUID CGItemSocketInfo::m_socketItem;

// STATIC: 0x00C20FE8
ItemStats_C* CGItemSocketInfo::m_socketItemStats;

namespace {
// Only an exhausted stack transfers its cursor lock to the socket window.
WOWGUID socketLocks[3];

int32_t PendingUses(WOWGUID gem) {
    auto& gems = CGItemSocketInfo::m_gemItems;
    return static_cast<int32_t>(std::count(std::begin(gems), std::end(gems), gem));
}

void ReleaseSocketLock(WOWGUID gem) {
    if (!gem) {
        return;
    }
    auto lock = std::find(std::begin(socketLocks), std::end(socketLocks), gem);
    if (lock != std::end(socketLocks)) {
        *lock = {};
        if (CGGameUI::GetCursorItem() != gem) {
            CGGameUI::UnlockItem(gem);
        }
    }
}

void ClearPendingGems() {
    auto& gems = CGItemSocketInfo::m_gemItems;
    std::fill(std::begin(gems), std::end(gems), WOWGUID{});
    for (WOWGUID lock : socketLocks) {
        ReleaseSocketLock(lock);
    }
}

CGItem_C* FindBagGem(WOWGUID guid, uint8_t& slot) {
    CGPlayer_C* player = ClntObjMgrGetActivePlayerObj();
    CGItem_C* gem = static_cast<CGItem_C*>(ClntObjMgrObjectPtr(guid, TYPE_ITEM, __FILE__, __LINE__));
    uint8_t bag;
    return player && gem && gem->m_item->m_itemFieldOwner == player->m_obj->m_guid &&
        player->GetPackAndSlot(gem, &bag, &slot) ? gem : nullptr;
}

bool IsBusyGem(const CGItem_C* gem) {
    return (gem->m_itemFlags & 1) &&
        std::find(std::begin(socketLocks), std::end(socketLocks), gem->m_obj->m_guid) == std::end(socketLocks);
}
}

// VERIFY: ea6a2aaa manual
// OFFSET: 0x005C4680
void CGItemSocketInfo::SetItem(WOWGUID item) {
    CGGameUI::UnlockItem(CGItemSocketInfo::m_socketItem);

    ClearPendingGems();
    CGItemSocketInfo::m_socketItemStats = nullptr;
    CGItemSocketInfo::m_socketItem = item;
    CGItem_C* object = static_cast<CGItem_C*>(ClntObjMgrObjectPtr(item, TYPE_ITEM, __FILE__, __LINE__));

    if (object) {
        WOWGUID none = WOWGUID();
        CGItemSocketInfo::m_socketItemStats = g_itemDBCache.GetRecord(object->m_obj->m_entryID, none, nullptr, nullptr, false);
    }

    if (CGItemSocketInfo::m_socketItemStats && item) {
        CGGameUI::LockItem(item);
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
    } else {
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_CLOSE, nullptr);
    }
}

// VERIFY: 21c9b3eb manual
// OFFSET: 0x005C4780
void CGItemSocketInfo::ClickSocket(uint32_t slot) {
    CGItem_C* target = static_cast<CGItem_C*>(ClntObjMgrObjectPtr(m_socketItem, TYPE_ITEM, __FILE__, __LINE__));
    if (slot >= 3 || !target || !m_socketItemStats || static_cast<int32_t>(slot) >= target->GetNumSockets()) {
        return;
    }

    WOWGUID previous = m_gemItems[slot];
    WOWGUID cursor = CGGameUI::GetCursorItem();
    WOWGUID selected = cursor;
    bool exhaustsStack = false;
    if (cursor) {
        uint8_t bagSlot;
        CGItem_C* gem = FindBagGem(cursor, bagSlot);
        ItemStats_C* stats = gem ? gem->GetStats() : nullptr;
        GemPropertiesRec* properties = stats && stats->m_gemProperties ? g_gemPropertiesDB.GetRecord(stats->m_gemProperties) : nullptr;
        if (!properties || properties->m_enchantID <= 0) {
            return;
        }
        bool metaSocket = (m_socketItemStats->m_socketColor[slot] & 1) != 0;
        if (metaSocket != ((properties->m_type & 1) != 0)) {
            CGGameUI::DisplayError(metaSocket ? ERR_SOCKETING_REQUIRES_META_GEM : ERR_SOCKETING_META_GEM_ONLY_IN_METASLOT);
            return;
        }
        if (target->GetEnchantmentId(slot + 2) == static_cast<uint32_t>(properties->m_enchantID)) {
            selected = {}; // Keep the installed gem without reserving another copy.
        } else {
            int32_t needed = PendingUses(cursor) + (previous != cursor);
            if (needed > gem->m_item->m_itemFieldStackCount) {
                CGGameUI::DisplayError(ERR_ITEM_NOT_FOUND);
                return;
            }
            exhaustsStack = needed == gem->m_item->m_itemFieldStackCount;
        }
    }

    uint8_t previousSlot = 0;
    CGItem_C* displaced = previous && previous != cursor ? FindBagGem(previous, previousSlot) : nullptr;
    WOWGUID returnContainer = displaced && !IsBusyGem(displaced) ? displaced->m_item->m_itemFieldContained : WOWGUID{};
    ReleaseSocketLock(previous);
    ReleaseSocketLock(cursor);
    m_gemItems[slot] = selected;
    if (exhaustsStack) {
        socketLocks[slot] = selected;
        CGGameUI::LockItem(selected);
    }
    CGGameUI::ClearCursor(!exhaustsStack, 1);
    if (returnContainer) {
        CGGameUI::SetCursorItem(previous, returnContainer, previousSlot, 1, 0, 1);
        CGGameUI::LockItem(previous);
    }
    FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
}

// VERIFY: c7291b92 manual
// OFFSET: 0x005C48D0
int32_t CGItemSocketInfo::GemMatchesSocket(const ItemStats_C* item, const ItemStats_C* gem, int32_t socket) {
    if (!item || !gem) {
        return 0;
    }

    uint32_t color = item->m_socketColor[socket];

    if (!color) {
        return 1;
    }

    GemPropertiesRec* properties = g_gemPropertiesDB.GetRecord(gem->m_gemProperties);

    if (!properties) {
        return 0;
    }

    int32_t type = properties->m_type;
    int32_t match = 0;

    if ((type & 1) && (color & 1)) {
        match = 1;
    }

    if ((type & 2) && (color & 2)) {
        match = 1;
    }

    if ((type & 4) && (color & 4)) {
        match = 1;
    }

    if ((type & 8) && (color & 8)) {
        return 1;
    }

    return match;
}

// VERIFY: fddce4cd auto
// OFFSET: 0x005C44D0
void EnchantItemCacheCallback(int32_t id, const WOWGUID& guid, void* param, bool success) {
    if (success) {
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
    }
}

// VERIFY: 147f3731 auto
// OFFSET: 0x005C44F0
void CGItemSocketInfo::EnterWorld() {
    CGItemSocketInfo::m_socketItem = WOWGUID{ 0 };
    CGItemSocketInfo::m_socketItemStats = nullptr;
    std::fill(std::begin(m_gemItems), std::end(m_gemItems), WOWGUID{});
    std::fill(std::begin(socketLocks), std::end(socketLocks), WOWGUID{});
}

// VERIFY: a44ae1bf manual
// OFFSET: 0x005C4970
bool CGItemSocketInfo::IsSocketItemBoundTradeable() {
    CGItem_C* item = static_cast<CGItem_C*>(ClntObjMgrObjectPtr(CGItemSocketInfo::m_socketItem, TYPE_ITEM, __FILE__, __LINE__));

    if (!item) {
        return false;
    }

    return item->IsBound() && !item->IsBoundForTrade();
}

// VERIFY: 53eae933 manual
// OFFSET: 0x005C4FF0
void CGItemSocketInfo::Accept() {
    if (!CGItemSocketInfo::m_socketItem) {
        return;
    }

    int32_t count = 0;
    WOWGUID cursor = CGGameUI::GetCursorItem();
    CDataStore msg;
    msg.Put(static_cast<uint32_t>(CMSG_SOCKET_GEMS));
    msg.Put(CGItemSocketInfo::m_socketItem.m_guid);

    for (uint32_t i = 0; i < 3; i++) {
        if (WOWGUID source = m_gemItems[i]) {
            uint8_t bagSlot;
            CGItem_C* gem = FindBagGem(source, bagSlot);
            if (!gem || PendingUses(source) > gem->m_item->m_itemFieldStackCount) {
                CGGameUI::DisplayError(ERR_ITEM_NOT_FOUND);
                return;
            }
            if (IsBusyGem(gem) && source != cursor) {
                CGGameUI::DisplayError(ERR_ITEM_LOCKED);
                return;
            }
            ++count;
        }

        msg.Put(CGItemSocketInfo::m_gemItems[i].m_guid);
    }

    if (count) {
        msg.Finalize();
        ClientServices::Send2(&msg);
        bool usedCursor = cursor && PendingUses(cursor);
        ClearPendingGems();
        if (usedCursor) {
            CGGameUI::ClearCursor(1, 1);
        }
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
    }
}

// VERIFY: 5ccf6cd7 manual
// OFFSET: 0x005C50E0
bool CGItemSocketInfo::IsSocketItemRefundable() {
    CGItem_C* item = static_cast<CGItem_C*>(ClntObjMgrObjectPtr(CGItemSocketInfo::m_socketItem, TYPE_ITEM, __FILE__, __LINE__));

    if (!item) {
        return false;
    }

    CGItem_C::ItemPurchaseData* purchase = item->m_itemPurchaseData;

    if (!purchase || item->HasEnchantments()) {
        return false;
    }

    CGPlayer_C* player = ClntObjMgrGetActivePlayerObj();
    return static_cast<int32_t>(purchase->m_refundTimeLeft + 7200 - player->GetPlayedTime()) > 0;
}

// VERIFY: 47e2ebf9 auto
// OFFSET: 0x005C4EE0
void CGItemSocketInfo::LeaveWorld() {
    CGItemSocketInfo::SetItem(WOWGUID{ 0 });
}

// VERIFY: e9a41a83 auto
// OFFSET: 0x005C4EF0
void CGItemSocketInfo::UpdateItem(WOWGUID item) {
    CGPlayer_C* player = ClntObjMgrGetActivePlayerObj();

    if (player) {
        player->CountEquippedGems();
    }

    if (item == CGItemSocketInfo::m_socketItem) {
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
    }
}

void CGItemSocketInfo::OnItemUnlocked(WOWGUID item) {
    if (m_socketItem) {
        std::replace(std::begin(socketLocks), std::end(socketLocks), item, WOWGUID{});
    }
}

// VERIFY: db24a767 manual
// OFFSET: 0x005C4F40
void CGItemSocketInfo::RemoveItem(WOWGUID item) {
    if (item == CGItemSocketInfo::m_socketItem) {
        CGItemSocketInfo::SetItem(WOWGUID{ 0 });
        return;
    }

    if (item && PendingUses(item)) {
        OnItemUnlocked(item);
        std::replace(std::begin(m_gemItems), std::end(m_gemItems), item, WOWGUID{});
        FrameScript_SignalEvent(SCRIPT_EVENT_SOCKET_INFO_UPDATE, nullptr);
    }

    CGPlayer_C* player = ClntObjMgrGetActivePlayerObj();

    if (player) {
        player->CountEquippedGems();
    }
}
