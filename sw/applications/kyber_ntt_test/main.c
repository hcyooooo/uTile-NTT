#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../../include/pq_xif.h"

#define KYBER_N 256u
#define NUM_RANDOM_CASES 8u

static const int16_t zetas[128] = {
    -1044,  -758,  -359, -1517,  1493,  1422,   287,   202,
     -171,   622,  1577,   182,   962, -1202, -1474,  1468,
      573, -1325,   264,   383,  -829,  1458, -1602,  -130,
     -681,  1017,   732,   608, -1542,   411,  -205, -1571,
     1223,   652,  -552,  1015, -1293,  1491,  -282, -1544,
      516,    -8,  -320,  -666, -1618, -1162,   126,  1469,
     -853,   -90,  -271,   830,   107, -1421,  -247,  -951,
     -398,   961, -1508,  -725,   448, -1065,   677, -1275,
    -1103,   430,   555,   843, -1251,   871,  1550,   105,
      422,   587,   177,  -235,  -291,  -460,  1574,  1653,
     -246,   778,  1159,  -147,  -777,  1483,  -602,  1119,
    -1590,   644,  -872,   349,   418,   329,  -156,   -75,
      817,  1097,   603,   610,  1322, -1285, -1465,   384,
    -1215,  -136,  1218, -1335,  -874,   220, -1187, -1659,
    -1185, -1530, -1278,   794, -1510,  -854,  -870,   478,
     -108,  -308,   996,   991,   958, -1460,  1522,  1628
};

static inline int16_t montgomery_reduce_ref(int32_t a) {
    int16_t t;

    t = (int16_t)((int16_t)a * PQ_XIF_QINV);
    t = (int16_t)((a - (int32_t)t * PQ_XIF_Q) >> 16);
    return t;
}

static inline int16_t fqmul_ref(int16_t a, int16_t b) {
    return montgomery_reduce_ref((int32_t)a * b);
}

static inline uint16_t canonicalize_coeff(int32_t value) {
    int32_t reduced = value % (int32_t)PQ_XIF_Q;

    if (reduced < 0) {
        reduced += (int32_t)PQ_XIF_Q;
    }

    return (uint16_t)reduced;
}

static void poly_ntt_ref(int16_t r[KYBER_N]) {
    unsigned int len;
    unsigned int start;
    unsigned int j;
    unsigned int k;
    int16_t t;
    int16_t zeta;

    k = 1u;
    for (len = 128u; len >= 2u; len >>= 1u) {
        for (start = 0u; start < KYBER_N; start = j + len) {
            zeta = zetas[k++];
            for (j = start; j < start + len; ++j) {
                t = fqmul_ref(zeta, r[j + len]);
                r[j + len] = r[j] - t;
                r[j] = r[j] + t;
            }
        }
    }
}

static void poly_ntt_xif(int16_t r[KYBER_N]) {
    unsigned int len;
    unsigned int start;
    unsigned int j;
    unsigned int k;
    int16_t zeta;

    k = 1u;
    for (len = 128u; len >= 2u; len >>= 1u) {
        for (start = 0u; start < KYBER_N; start = j + len) {
            zeta = zetas[k++];
            for (j = start; j < start + len; j += 2u) {
                // Keep the reference loop nest intact and only swap the
                // 2-coefficient butterfly inner kernel for packed XIF ops.
                uint32_t packed_a = pq_pack_u16x2((uint16_t)r[j], (uint16_t)r[j + 1u]);
                uint32_t packed_b = pq_pack_u16x2((uint16_t)r[j + len], (uint16_t)r[j + len + 1u]);
                uint32_t packed_t = pq_mont2(packed_b, zeta);
                uint32_t packed_u = pq_addq2(packed_a, packed_t);
                uint32_t packed_v = pq_subq2(packed_a, packed_t);

                r[j] = (int16_t)pq_unpack_u16x2_lane0(packed_u);
                r[j + 1u] = (int16_t)pq_unpack_u16x2_lane1(packed_u);
                r[j + len] = (int16_t)pq_unpack_u16x2_lane0(packed_v);
                r[j + len + 1u] = (int16_t)pq_unpack_u16x2_lane1(packed_v);
            }
        }
    }
}

static void fill_zero_case(int16_t poly[KYBER_N]) {
    memset(poly, 0, KYBER_N * sizeof(poly[0]));
}

static void fill_ramp_case(int16_t poly[KYBER_N]) {
    for (unsigned int i = 0; i < KYBER_N; ++i) {
        poly[i] = (int16_t)((13u * i + 7u) % PQ_XIF_Q);
    }
}

static void fill_random_case(int16_t poly[KYBER_N], uint32_t *state) {
    for (unsigned int i = 0; i < KYBER_N; ++i) {
        *state = (*state * 1664525u) + 1013904223u;
        poly[i] = (int16_t)(*state % PQ_XIF_Q);
    }
}

static int compare_ntt_case(const char *name, int16_t poly_in[KYBER_N]) {
    int16_t ref[KYBER_N];
    int16_t xif[KYBER_N];

    memcpy(ref, poly_in, sizeof(ref));
    memcpy(xif, poly_in, sizeof(xif));

    poly_ntt_ref(ref);
    poly_ntt_xif(xif);

    for (unsigned int i = 0; i < KYBER_N; ++i) {
        // The official reference keeps non-canonical representatives, while
        // the XIF instructions always return values in [0, q-1].
        uint16_t ref_coeff = canonicalize_coeff(ref[i]);
        uint16_t xif_coeff = canonicalize_coeff(xif[i]);

        if (ref_coeff != xif_coeff) {
            printf(
                "kyber_ntt mismatch in %s @%u: ref_raw=%d ref=0x%04x xif=0x%04x\n",
                name,
                i,
                (int)ref[i],
                (unsigned)ref_coeff,
                (unsigned)xif_coeff
            );
            return 1;
        }
    }

    return 0;
}

int main(void) {
    int16_t poly[KYBER_N];
    uint32_t random_state = 0x31415926u;
    unsigned int total_cases = 0u;
    int errors = 0;

    fill_zero_case(poly);
    errors += compare_ntt_case("zero", poly);
    ++total_cases;

    fill_ramp_case(poly);
    errors += compare_ntt_case("ramp", poly);
    ++total_cases;

    for (unsigned int i = 0; i < NUM_RANDOM_CASES; ++i) {
        char case_name[24];

        fill_random_case(poly, &random_state);
        snprintf(case_name, sizeof(case_name), "random_%u", i);
        errors += compare_ntt_case(case_name, poly);
        ++total_cases;
    }

    if (errors != 0) {
        printf("kyber_ntt test failed: %d mismatches\n", errors);
        return EXIT_FAILURE;
    }

    printf("kyber_ntt test passed (%u cases)\n", total_cases);
    return EXIT_SUCCESS;
}
