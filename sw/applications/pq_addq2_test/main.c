#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define PQ_Q 3329u

typedef struct {
    uint16_t a0;
    uint16_t a1;
    uint16_t b0;
    uint16_t b1;
} pq_addq2_testvec_t;

static inline uint32_t pq_pack_u16x2(uint16_t lane0, uint16_t lane1) {
    return ((uint32_t)lane1 << 16) | lane0;
}

static inline uint16_t pq_add_mod_q_sw(uint16_t lhs, uint16_t rhs) {
    uint32_t sum = (uint32_t)lhs + (uint32_t)rhs;
    return (sum >= PQ_Q) ? (uint16_t)(sum - PQ_Q) : (uint16_t)sum;
}

static inline uint32_t pq_addq2_sw(uint32_t packed_a, uint32_t packed_b) {
    uint16_t a0 = (uint16_t)(packed_a & 0xffffu);
    uint16_t a1 = (uint16_t)(packed_a >> 16);
    uint16_t b0 = (uint16_t)(packed_b & 0xffffu);
    uint16_t b1 = (uint16_t)(packed_b >> 16);

    return pq_pack_u16x2(
        pq_add_mod_q_sw(a0, b0),
        pq_add_mod_q_sw(a1, b1)
    );
}

static inline uint32_t pq_addq2_hw(uint32_t packed_a, uint32_t packed_b) {
    uint32_t result;
    asm volatile(
        ".insn r 0x0b, 0, 0, %0, %1, %2"
        : "=r"(result)
        : "r"(packed_a), "r"(packed_b)
    );
    return result;
}

int main(void) {
    static const pq_addq2_testvec_t testvecs[] = {
        {0u, 0u, 0u, 0u},
        {PQ_Q - 1u, PQ_Q - 1u, 0u, 0u},
        {PQ_Q - 1u, PQ_Q - 1u, 1u, 1u},
        {0u, PQ_Q - 1u, 1u, 0u},
        {1u, PQ_Q - 2u, PQ_Q - 1u, 2u},
        {123u, 2048u, 3210u, 1281u},
    };

    int errors = 0;

    for (size_t i = 0; i < sizeof(testvecs) / sizeof(testvecs[0]); ++i) {
        uint32_t packed_a = pq_pack_u16x2(testvecs[i].a0, testvecs[i].a1);
        uint32_t packed_b = pq_pack_u16x2(testvecs[i].b0, testvecs[i].b1);
        uint32_t expected = pq_addq2_sw(packed_a, packed_b);
        uint32_t observed = pq_addq2_hw(packed_a, packed_b);

        if (observed != expected) {
            printf(
                "pq.addq2 mismatch @%u: a=0x%08x b=0x%08x exp=0x%08x got=0x%08x\n",
                (unsigned)i,
                (unsigned)packed_a,
                (unsigned)packed_b,
                (unsigned)expected,
                (unsigned)observed
            );
            ++errors;
        }
    }

    if (errors != 0) {
        printf("pq.addq2 test failed: %d mismatches\n", errors);
        return EXIT_FAILURE;
    }

    printf("pq.addq2 test passed (%u vectors)\n",
           (unsigned)(sizeof(testvecs) / sizeof(testvecs[0])));
    return EXIT_SUCCESS;
}
