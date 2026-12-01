// Just enough of the game for ItemSocketInfo.cpp. Item locks and the cursor behave as in GameUI.cpp.
#pragma once
#include <cstdint>
#include <map>
#include <memory>
#include <vector>

struct WOWGUID {
    uint64_t m_guid = 0;
    explicit operator bool() const { return m_guid != 0; }
    bool operator==(const WOWGUID&) const = default;
};

enum { TYPE_ITEM = 2, CMSG_SOCKET_GEMS = 0x347 };
enum { SCRIPT_EVENT_SOCKET_INFO_UPDATE = 1, SCRIPT_EVENT_SOCKET_INFO_CLOSE };
enum { ERR_ITEM_NOT_FOUND = 25, ERR_ITEM_LOCKED = 33,
       ERR_SOCKETING_REQUIRES_META_GEM = 0x22A, ERR_SOCKETING_META_GEM_ONLY_IN_METASLOT = 0x22B };

class ItemStats_C {
public:
    uint32_t m_gemProperties = 0;
    uint32_t m_socketColor[3] = {};
};
struct GemPropertiesRec { int32_t m_enchantID = 0; uint32_t m_type = 0; };
struct GemPropertiesDB {
    std::map<uint32_t, GemPropertiesRec> records;
    GemPropertiesRec* GetRecord(uint32_t id) { return records.count(id) ? &records[id] : nullptr; }
};
inline GemPropertiesDB g_gemPropertiesDB;

struct CGObjectData { WOWGUID m_guid; uint32_t m_entryID = 0; };
struct CGItemData { WOWGUID m_itemFieldOwner, m_itemFieldContained; int32_t m_itemFieldStackCount = 0; };
class CGObject_C { public: CGObjectData object; CGObjectData* m_obj = &object; };

class CGItemSocketInfoHook { public: static void Unlocked(WOWGUID); };

class CGItem_C : public CGObject_C {
public:
    struct ItemPurchaseData { uint32_t m_refundTimeLeft = 0; };
    CGItemData data;
    CGItemData* m_item = &data;
    ItemStats_C* stats = nullptr;
    uint32_t m_itemFlags = 0;
    ItemPurchaseData* m_itemPurchaseData = nullptr;
    uint32_t enchant[8] = {};
    bool Locked() const { return m_itemFlags & 1; }
    ItemStats_C* GetStats() const { return stats; }
    int32_t GetNumSockets() { return 3; }
    uint32_t GetEnchantmentId(uint32_t slot) { return slot >= 2 ? enchant[slot - 2] : 0; }
    bool IsBound() { return false; }
    bool IsBoundForTrade() { return false; }
    bool HasEnchantments() { return false; }
};

class CGPlayer_C : public CGObject_C {
public:
    bool GetPackAndSlot(const CGItem_C*, uint8_t* bag, uint8_t* slot) { *bag = 255; *slot = 23; return true; }
    void CountEquippedGems() {}
    uint32_t GetPlayedTime() { return 0; }
};

struct World {
    std::map<uint64_t, std::unique_ptr<CGItem_C>> items;
    CGPlayer_C player;
    WOWGUID cursor;
    int error = 0;
    std::vector<uint64_t> sent;
    static World& Get() { static World world; world.player.object.m_guid = {77}; return world; }
    CGItem_C* Add(WOWGUID guid, ItemStats_C* stats, int count, WOWGUID bag) {
        auto item = std::make_unique<CGItem_C>();
        item->object.m_guid = guid;
        item->object.m_entryID = static_cast<uint32_t>(guid.m_guid);
        item->data.m_itemFieldOwner = player.object.m_guid;
        item->data.m_itemFieldContained = bag;
        item->data.m_itemFieldStackCount = count;
        item->stats = stats;
        return (items[guid.m_guid] = std::move(item)).get();
    }
    CGItem_C* Find(WOWGUID guid) { return items.count(guid.m_guid) ? items[guid.m_guid].get() : nullptr; }
    bool Locked(WOWGUID guid) { return Find(guid)->Locked(); }
    void PickUp(WOWGUID guid);
};

inline CGObject_C* ClntObjMgrObjectPtr(WOWGUID guid, int, const char*, int) { return World::Get().Find(guid); }
inline CGPlayer_C* ClntObjMgrGetActivePlayerObj() { return &World::Get().player; }

struct CGGameUI {
    static void LockItem(WOWGUID guid) { if (auto* item = World::Get().Find(guid)) item->m_itemFlags |= 1; }
    static void UnlockItem(WOWGUID guid) {
        auto* item = World::Get().Find(guid);
        if (item && item->Locked()) {
            item->m_itemFlags &= ~1u;
            CGItemSocketInfoHook::Unlocked(guid);
        }
    }
    static WOWGUID GetCursorItem() { return World::Get().cursor; }
    static void ClearCursor(int unlock, int) {
        WOWGUID held = World::Get().cursor;
        if (unlock && held) UnlockItem(held);
        World::Get().cursor = {};
    }
    static void SetCursorItem(WOWGUID item, WOWGUID, uint32_t, int unlock, int, int) {
        ClearCursor(unlock, 1);
        World::Get().cursor = item;
    }
    static void DisplayError(int error) { World::Get().error = error; }
};
// Picking an item up from a bag also locks it.
inline void World::PickUp(WOWGUID guid) {
    CGGameUI::SetCursorItem(guid, {9}, 0, 1, 0, 0);
    CGGameUI::LockItem(guid);
}

inline void FrameScript_SignalEvent(int, const char*) {}
struct CDataStore {
    std::vector<uint64_t> values;
    void Put(uint32_t) {}
    void Put(uint64_t value) { values.push_back(value); }
    void Finalize() {}
};
struct ClientServices { static void Send2(CDataStore* message) { World::Get().sent = message->values; } };
struct ItemCache {
    ItemStats_C* GetRecord(uint32_t id, const WOWGUID&, void (*)(int32_t, const WOWGUID&, void*, bool), void*, bool) {
        auto* item = World::Get().Find({id});
        return item ? item->stats : nullptr;
    }
};
inline ItemCache g_itemDBCache;
