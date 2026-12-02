#ifndef WOW_COMMON_COMPONENTCORE_CHARACTERROWS_HPP
#define WOW_COMMON_COMPONENTCORE_CHARACTERROWS_HPP

// Splits independent rows of character atlas work across a few helper threads, so characters finish appearing
// sooner. Callbacks must write disjoint output per row. WXL_CHARACTER_THREADS=0 keeps everything on the caller.

#include <algorithm>
#include <atomic>
#include <condition_variable>
#include <cstdint>
#include <cstdlib>
#include <mutex>
#include <thread>
#include <type_traits>
#include <xmmintrin.h>

namespace wxl::compositor {

class RowPool {
public:
    using Function = void (*)(void* context, uint32_t begin, uint32_t end);

    explicit RowPool(unsigned helpers) {
        for (unsigned i = 0; i < helpers; ++i) std::thread([this] { Help(); }).detach();
        m_helpers = helpers;
    }

    // Returns after every row ran. A second caller arriving while the pool is busy runs its rows itself.
    void Run(uint32_t rows, uint32_t chunk, Function function, void* context) {
        std::unique_lock<std::mutex> owner(m_owner, std::try_to_lock);
        if (!owner || !m_helpers || !chunk || rows <= chunk) {
            function(context, 0, rows);
            return;
        }
        {
            std::lock_guard<std::mutex> lock(m_lock);
            m_function = function;
            m_context = context;
            m_rows = rows;
            m_chunk = chunk;
            // Compression is floating point: helpers use the caller's rounding and flush modes.
            m_csr = _mm_getcsr();
            m_next.store(0, std::memory_order_relaxed);
            m_pending = m_helpers;
            ++m_generation;
        }
        m_start.notify_all();
        Take(function, context, rows, chunk);
        std::unique_lock<std::mutex> lock(m_lock);
        m_done.wait(lock, [this] { return !m_pending; });
    }

    // The process-wide pool. Deliberately never destroyed: its detached threads sleep until process exit.
    static RowPool& Shared() {
        static RowPool* pool = new RowPool(DefaultHelpers());
        return *pool;
    }

    static unsigned DefaultHelpers() {
        const char* value = std::getenv("WXL_CHARACTER_THREADS");
        if (value && value[0] == '0' && !value[1]) return 0;
        const unsigned cores = std::thread::hardware_concurrency();
        return cores > 4 ? 3 : 0;
    }

private:
    void Take(Function function, void* context, uint32_t rows, uint32_t chunk) {
        for (;;) {
            const uint32_t begin = m_next.fetch_add(chunk, std::memory_order_relaxed);
            if (begin >= rows) return;
            function(context, begin, std::min(rows, begin + chunk));
        }
    }

    void Help() {
        uint64_t seen = 0;
        std::unique_lock<std::mutex> lock(m_lock);
        for (;;) {
            m_start.wait(lock, [&] { return m_generation != seen; });
            seen = m_generation;
            const auto function = m_function;
            void* context = m_context;
            const uint32_t rows = m_rows, chunk = m_chunk;
            const unsigned csr = m_csr;
            lock.unlock();
            _mm_setcsr(csr);
            Take(function, context, rows, chunk);
            lock.lock();
            if (!--m_pending) m_done.notify_one();
        }
    }

    std::mutex m_owner, m_lock;
    std::condition_variable m_start, m_done;
    std::atomic<uint32_t> m_next{0};
    Function m_function = nullptr;
    void* m_context = nullptr;
    uint32_t m_rows = 0, m_chunk = 0;
    unsigned m_helpers = 0, m_pending = 0, m_csr = 0;
    uint64_t m_generation = 0;
};

template<class Body>
void ForRows(uint32_t rows, uint32_t chunk, Body&& body) {
    RowPool::Shared().Run(rows, chunk, [](void* context, uint32_t begin, uint32_t end) {
        (*static_cast<std::remove_reference_t<Body>*>(context))(begin, end);
    }, const_cast<void*>(static_cast<const void*>(&body)));
}

} // namespace wxl::compositor
#endif
