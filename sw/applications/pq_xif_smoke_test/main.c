#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "../../include/pq_xif.h"

static inline uint16_t pq_add_mod_q_sw(uint16_t lhs, uint16_t rhs) {
    uint32_t sum = (uint32_t)lhs + (uint32_t)rhs;
    return (sum >= PQ_XIF_Q) ? (uint16_t)(sum - PQ_XIF_Q) : (uint16_t)sum;
}

static inline uint16_t pq_sub_mod_q_sw(uint16_t lhs, uint16_t rhs) {
    return (lhs >= rhs) ? (uint16_t)(lhs - rhs) : (uint16_t)(lhs + PQ_XIF_Q - rhs);
}

static inline int16_t pq_montgomery_reduce_sw(int32_t a) {
    int16_t t = (int16_t)((int16_t)a * PQ_XIF_QINV);
    return (int16_t)((a - (int32_t)t * PQ_XIF_Q) >> 16);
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

int main(void) {
    int errors = 0;

    uint32_t packed_a = pq_pack_u16x2(17u, PQ_XIF_Q - 1u);
    uint32_t packed_b = pq_pack_u16x2(PQ_XIF_Q - 1u, 1u);
    uint32_t add_expected = pq_pack_u16x2(
        pq_add_mod_q_sw(17u, PQ_XIF_Q - 1u),
        pq_add_mod_q_sw(PQ_XIF_Q - 1u, 1u)
    );
    uint32_t sub_expected = pq_pack_u16x2(
        pq_sub_mod_q_sw(17u, PQ_XIF_Q - 1u),
        pq_sub_mod_q_sw(PQ_XIF_Q - 1u, 1u)
    );
    int16_t zeta = -1044;
    uint32_t mont_expected = pq_pack_u16x2(
        pq_canonicalize_sw(pq_montgomery_reduce_sw((int32_t)pq_unpack_u16x2_lane0(packed_a) * zeta)),
        pq_canonicalize_sw(pq_montgomery_reduce_sw((int32_t)pq_unpack_u16x2_lane1(packed_a) * zeta))
    );

    if (pq_unpack_u16x2_lane0(packed_a) != 17u || pq_unpack_u16x2_lane1(packed_a) != (PQ_XIF_Q - 1u)) {
        printf("pq_xif pack/unpack failed: packed_a=0x%08x\n", (unsigned)packed_a);
        ++errors;
    }

    if (pq_addq2(packed_a, packed_b) != add_expected) {
        printf("pq_xif addq2 smoke failed\n");
        ++errors;
    }

    if (pq_subq2(packed_a, packed_b) != sub_expected) {
        printf("pq_xif subq2 smoke failed\n");
        ++errors;
    }

    if (pq_mont2(packed_a, zeta) != mont_expected) {
        printf("pq_xif mont2 smoke failed\n");
        ++errors;
    }

    if (errors != 0) {
        printf("pq_xif smoke test failed: %d errors\n", errors);
        return EXIT_FAILURE;
    }

    printf("pq_xif smoke test passed\n");
    return EXIT_SUCCESS;
}
