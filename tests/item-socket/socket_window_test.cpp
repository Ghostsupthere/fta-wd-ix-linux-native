// The socket window's state machine, built from ItemSocketInfo.cpp against stand-ins (see run.py).
#include "ItemSocketInfo.cpp"
#include <cassert>
#include <cstdio>

void CGItemSocketInfoHook::Unlocked(WOWGUID guid) { CGItemSocketInfo::OnItemUnlocked(guid); } // CGItem_C::Unlock

const WOWGUID kTarget{1}, kGems{2}, kMeta{3}, kBag{9};

int main() {
    World& w = World::Get();
    ItemStats_C target, gem, meta;
    target.m_socketColor[0] = 2; target.m_socketColor[1] = 4; target.m_socketColor[2] = 1;
    gem.m_gemProperties = 1; meta.m_gemProperties = 2;
    g_gemPropertiesDB.records[1] = {500, 2};
    g_gemPropertiesDB.records[2] = {600, 1};
    w.Add(kTarget, &target, 1, kBag);
    CGItem_C* stack = w.Add(kGems, &gem, 2, kBag);
    CGItem_C* metaGem = w.Add(kMeta, &meta, 1, kBag);
    auto pending = [](int i) { return CGItemSocketInfo::m_gemItems[i]; };

    CGItemSocketInfo::EnterWorld();
    CGItemSocketInfo::SetItem(kTarget);
    assert(w.Locked(kTarget));

    // One gem of two: the stack stays usable. The second use takes the last gem and locks it.
    w.PickUp(kGems);
    CGItemSocketInfo::ClickSocket(0);
    assert(pending(0) == kGems && !CGGameUI::GetCursorItem() && !stack->Locked());
    w.PickUp(kGems);
    CGItemSocketInfo::ClickSocket(1);
    assert(pending(1) == kGems && !CGGameUI::GetCursorItem() && stack->Locked());

    // Clicking a filled socket with an empty cursor hands the stack back and frees that socket.
    CGItemSocketInfo::ClickSocket(0);
    assert(!pending(0) && pending(1) == kGems && CGGameUI::GetCursorItem() == kGems);
    CGItemSocketInfo::ClickSocket(0);
    assert(pending(0) == kGems && stack->Locked() && !CGGameUI::GetCursorItem());

    // A meta gem only fits the meta socket, and a plain gem does not fit it.
    w.PickUp(kMeta);
    CGItemSocketInfo::ClickSocket(1);
    assert(w.error == ERR_SOCKETING_META_GEM_ONLY_IN_METASLOT && pending(1) == kGems);
    assert(CGGameUI::GetCursorItem() == kMeta);
    CGItemSocketInfo::ClickSocket(2);
    assert(pending(2) == kMeta && metaGem->Locked() && !CGGameUI::GetCursorItem());

    // Apply names the stack once per socket, then lets go of everything.
    CGItemSocketInfo::Accept();
    assert((w.sent == std::vector<uint64_t>{kTarget.m_guid, kGems.m_guid, kGems.m_guid, kMeta.m_guid}));
    assert(!pending(0) && !pending(1) && !pending(2) && !stack->Locked() && !metaGem->Locked());

    // More sockets than gems is refused.
    stack->data.m_itemFieldStackCount = 1;
    w.PickUp(kGems);
    CGItemSocketInfo::ClickSocket(0);
    assert(pending(0) == kGems && stack->Locked());
    CGGameUI::SetCursorItem(kGems, kBag, 0, 0, 0, 0);
    w.error = 0;
    CGItemSocketInfo::ClickSocket(1);
    assert(w.error == ERR_ITEM_NOT_FOUND && !pending(1));
    CGGameUI::ClearCursor(1, 1);

    // The gem already in a socket is not reserved again.
    stack->data.m_itemFieldStackCount = 2;
    CGItemSocketInfo::SetItem(kTarget);
    w.items[kTarget.m_guid]->enchant[1] = 500;
    w.PickUp(kGems);
    CGItemSocketInfo::ClickSocket(1);
    assert(!pending(1) && !CGGameUI::GetCursorItem() && !stack->Locked());

    // Something that is not a gem stays on the cursor.
    w.PickUp(kTarget);
    CGItemSocketInfo::ClickSocket(0);
    assert(CGGameUI::GetCursorItem() == kTarget && !pending(0));
    CGGameUI::ClearCursor(0, 1);

    // Closing the window, or losing the gem, releases its lock.
    w.PickUp(kMeta);
    CGItemSocketInfo::ClickSocket(2);
    CGItemSocketInfo::RemoveItem(kMeta);
    assert(!pending(2));
    w.PickUp(kMeta);
    CGItemSocketInfo::ClickSocket(2);
    CGItemSocketInfo::LeaveWorld();
    assert(!pending(2) && !metaGem->Locked() && !w.Locked(kTarget));

    std::puts("Socket window: stacked gems, meta rules, cursor locks and the apply packet passed");
}
