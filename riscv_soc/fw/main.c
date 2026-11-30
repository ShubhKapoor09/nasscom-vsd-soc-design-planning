// Bare-metal firmware for rvsoc (picorv32, RV32I — no hardware multiply/divide).
// Exercises the CPU and every peripheral and returns 1 (PASS) if all self-checks succeed.
#include <stdint.h>

#define REG(a)     (*(volatile uint32_t *)(a))
#define UART_DATA  REG(0x10000000)
#define UART_DIV   REG(0x10000004)
#define GPIO_OUT   REG(0x20000000)
#define GPIO_IN    REG(0x20000004)
#define TIMER      REG(0x30000000)

/* ---------- freestanding helpers (gcc may emit calls to these) ---------- */
void *memset(void *d, int c, unsigned n) { uint8_t *p = d; while (n--) *p++ = (uint8_t)c; return d; }
void *memcpy(void *d, const void *s, unsigned n) { uint8_t *p = d; const uint8_t *q = s; while (n--) *p++ = *q++; return d; }

/* ---------- UART ---------- */
static void uart_putc(char c) { while (UART_DATA & 1) ; UART_DATA = (uint8_t)c; }
static void uart_puts(const char *s) { while (*s) uart_putc(*s++); }
static void uart_puthex(uint32_t v) {
    for (int i = 28; i >= 0; i -= 4) uart_putc("0123456789abcdef"[(v >> i) & 15]);
}
static void uart_putdec(uint32_t v) {              // no divide instruction: subtract powers of ten
    static const uint32_t p10[10] = {1000000000u, 100000000u, 10000000u, 1000000u, 100000u,
                                     10000u, 1000u, 100u, 10u, 1u};
    int started = 0;
    for (int k = 0; k < 10; k++) {
        int d = 0;
        while (v >= p10[k]) { v -= p10[k]; d++; }
        if (d || started || k == 9) { uart_putc((char)('0' + d)); started = 1; }
    }
}

/* ---------- software multiply (shift-and-add) ---------- */
static uint32_t mul32(uint32_t a, uint32_t b) {
    uint32_t r = 0;
    while (b) { if (b & 1) r += a; a <<= 1; b >>= 1; }
    return r;
}

/* ---------- workloads ---------- */
static uint32_t fib(int n) {
    uint32_t a = 0, b = 1;
    for (int i = 0; i < n; i++) { uint32_t t = a + b; a = b; b = t; }
    return a;
}

static uint32_t factorial(int n) {
    uint32_t r = 1;
    for (int i = 2; i <= n; i++) r = mul32(r, (uint32_t)i);
    return r;
}

static uint32_t crc32(const char *s) {
    uint32_t crc = 0xFFFFFFFFu;
    while (*s) {
        crc ^= (uint8_t)*s++;
        for (int k = 0; k < 8; k++) crc = (crc >> 1) ^ (0xEDB88320u & (0u - (crc & 1)));
    }
    return ~crc;
}

static void bubble_sort(int32_t *a, int n) {
    for (int i = 0; i < n - 1; i++)
        for (int j = 0; j < n - 1 - i; j++)
            if (a[j] > a[j + 1]) { int32_t t = a[j]; a[j] = a[j + 1]; a[j + 1] = t; }
}

static int errors;
static void check(const char *name, uint32_t got, uint32_t expected) {
    uart_puts(name); uart_puts(" = "); uart_putdec(got);
    uart_puts(" (0x"); uart_puthex(got); uart_puts(")");
    if (got == expected) uart_puts("  [OK]\r\n");
    else { uart_puts("  [FAIL] expected "); uart_putdec(expected); uart_puts("\r\n"); errors++; }
}

int main(void) {
    UART_DIV = 16;
    uart_puts("\r\n=== rvsoc: picorv32 RISC-V SoC (Sky130 hardened core) ===\r\n");

    /* 1. GPIO: walking-one LED pattern, then read the switches */
    for (int i = 0; i < 8; i++) GPIO_OUT = 1u << i;
    uint32_t sw = GPIO_IN & 0xff;
    GPIO_OUT = sw;
    check("gpio_in", sw, 0xA5);

    /* 2. Arithmetic workloads */
    check("fib(24)", fib(24), 46368);
    check("10!", factorial(10), 3628800);
    check("crc32(\"RISC-V on Sky130\")", crc32("RISC-V on Sky130"), 0x11fcdb8a);

    /* 3. Memory workload timed with the hardware timer */
    int32_t data[12] = {42, -7, 19, 0, 88, 3, -21, 64, 11, 5, 27, -2};
    uint32_t t0 = TIMER;
    bubble_sort(data, 12);
    uint32_t t1 = TIMER;
    int sorted = 1;
    for (int i = 0; i < 11; i++) if (data[i] > data[i + 1]) sorted = 0;
    uart_puts("sorted:");
    for (int i = 0; i < 12; i++) { uart_putc(' '); if (data[i] < 0) { uart_putc('-'); uart_putdec((uint32_t)-data[i]); } else uart_putdec((uint32_t)data[i]); }
    uart_puts("\r\n");
    check("sort ok", (uint32_t)sorted, 1);
    uart_puts("sort cycles = "); uart_putdec(t1 - t0); uart_puts("\r\n");

    uart_puts(errors ? "RESULT: FAIL\r\n" : "RESULT: PASS\r\n");
    GPIO_OUT = errors ? 0x0F : 0xFF;
    return errors ? 2 : 1;
}
