#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "../../include/pq_xif.h"

typedef struct {
    uint16_t coeff0;
    uint16_t coeff1;
    int16_t zeta;
} pq_mont2_testvec_t;

static inline int16_t pq_montgomery_reduce_sw(int32_t a) {
    int16_t t;

    t = (int16_t)((int16_t)a * PQ_XIF_QINV);
    t = (int16_t)((a - (int32_t)t * PQ_XIF_Q) >> 16);
    return t;
}

static inline uint16_t pq_canonicalize_sw(int16_t value) {
    int32_t canonical = value;

    if (canonical < 0) {
        canonical += PQ_XIF_Q;
    }
    if (canonical >= PQ_XIF_Q) {
        canonical -= PQ_XIF_Q;
    }

    return (uint16_t)canonical;
}

static inline uint32_t pq_mont2_sw(uint32_t packed_coeff, int16_t zeta) {
    uint16_t coeff0 = (uint16_t)(packed_coeff & 0xffffu);
    uint16_t coeff1 = (uint16_t)(packed_coeff >> 16);
    int16_t lane0 = pq_montgomery_reduce_sw((int32_t)coeff0 * zeta);
    int16_t lane1 = pq_montgomery_reduce_sw((int32_t)coeff1 * zeta);

    return pq_pack_u16x2(
        pq_canonicalize_sw(lane0),
        pq_canonicalize_sw(lane1)
    );
}

static int run_case(unsigned index, uint16_t coeff0, uint16_t coeff1, int16_t zeta) {
    uint32_t packed_coeff = pq_pack_u16x2(coeff0, coeff1);
    uint32_t expected = pq_mont2_sw(packed_coeff, zeta);
    uint32_t observed = pq_mont2(packed_coeff, zeta);

    if (observed == expected) {
        return 0;
    }

    printf(
        "pq.mont2 mismatch @%u: a=0x%08x zeta=%d exp=0x%08x got=0x%08x\n",
        index,
        (unsigned)packed_coeff,
        (int)zeta,
        (unsigned)expected,
        (unsigned)observed
    );
    return 1;
}

int main(void) {
    static const pq_mont2_testvec_t boundary_testvecs[] = {
        {0u, 0u, -1044},
        {1u, 1u, -1044},
        {PQ_XIF_Q - 1u, PQ_XIF_Q - 1u, -1044},
        {0u, PQ_XIF_Q - 1u, 1493},
        {123u, 2048u, -1517},
        {3210u, 7u, 1628},
    };
    static const int16_t real_zetas[] = {
        -1044, -758, -359, -1517,
        1493, 1422, 287, 202,
        -171, 622, 1577, 182,
        962, -1202, -1474, 1468,
    };

    int errors = 0;
    unsigned total = 0;
    uint32_t lcg_state = 0x12345678u;

    for (size_t i = 0; i < sizeof(boundary_testvecs) / sizeof(boundary_testvecs[0]); ++i) {
        errors += run_case(
            total++,
            boundary_testvecs[i].coeff0,
            boundary_testvecs[i].coeff1,
            boundary_testvecs[i].zeta
        );
    }

    for (size_t i = 0; i < sizeof(real_zetas) / sizeof(real_zetas[0]); ++i) {
        uint16_t coeff0 = (uint16_t)((37u * (uint32_t)i + 5u) % PQ_XIF_Q);
        uint16_t coeff1 = (uint16_t)((91u * (uint32_t)i + 17u) % PQ_XIF_Q);

        errors += run_case(total++, coeff0, coeff1, real_zetas[i]);
    }

    for (unsigned i = 0; i < 256u; ++i) {
        lcg_state = lcg_state * 1664525u + 1013904223u;
        uint16_t coeff0 = (uint16_t)(lcg_state % PQ_XIF_Q);
        lcg_state = lcg_state * 1664525u + 1013904223u;
        uint16_t coeff1 = (uint16_t)(lcg_state % PQ_XIF_Q);
        int16_t zeta = real_zetas[i % (sizeof(real_zetas) / sizeof(real_zetas[0]))];

        errors += run_case(total++, coeff0, coeff1, zeta);
    }

    if (errors != 0) {
        printf("pq.mont2 test failed: %d mismatches\n", errors);
        return EXIT_FAILURE;
    }

    printf("pq.mont2 test passed (%u vectors)\n", total);
    return EXIT_SUCCESS;
}
