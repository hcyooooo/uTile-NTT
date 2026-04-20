#ifndef PQ_XIF_H_
#define PQ_XIF_H_

#include <stdint.h>

#define PQ_XIF_Q 3329u
#define PQ_XIF_QINV 62209u

static inline uint32_t pq_pack_u16x2(uint16_t lane0, uint16_t lane1) {
    return ((uint32_t)lane1 << 16) | lane0;
}

static inline uint16_t pq_unpack_u16x2_lane0(uint32_t packed) {
    return (uint16_t)(packed & 0xffffu);
}

static inline uint16_t pq_unpack_u16x2_lane1(uint32_t packed) {
    return (uint16_t)(packed >> 16);
}

static inline uint32_t pq_addq2(uint32_t packed_a, uint32_t packed_b) {
    uint32_t result;

    __asm__ volatile(
        ".insn r 0x0b, 0, 0, %0, %1, %2"
        : "=r"(result)
        : "r"(packed_a), "r"(packed_b)
    );
    return result;
}

static inline uint32_t pq_subq2(uint32_t packed_a, uint32_t packed_b) {
    uint32_t result;

    __asm__ volatile(
        ".insn r 0x0b, 0, 1, %0, %1, %2"
        : "=r"(result)
        : "r"(packed_a), "r"(packed_b)
    );
    return result;
}

static inline uint32_t pq_mont2(uint32_t packed_coeff, int16_t zeta) {
    uint32_t result;
    uint32_t packed_zeta = (uint16_t)zeta;

    __asm__ volatile(
        ".insn r 0x0b, 0, 2, %0, %1, %2"
        : "=r"(result)
        : "r"(packed_coeff), "r"(packed_zeta)
    );
    return result;
}

#endif  // PQ_XIF_H_
