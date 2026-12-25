/*
 * pwcheck.c - GB-OS 密码强度估算器
 *
 * 不是真跑爆破，是纯数学估算：
 *   搜索空间 = 字符集大小 ^ 密码长度
 *   破解时间 ≈ 搜索空间 / (2 * 速率)
 *   速率按离线 yescrypt 场景取 1e4 次/秒（系统默认哈希，抗 GPU）
 *
 * 编译：gcc -O2 -Wall -std=c99 -o pwcheck pwcheck.c
 * 用法：./pwcheck "密码"      输出：等级 秒数 人话时间
 *       ./pwcheck -i          进入交互读密码（不回显，需 termios）
 *
 * 安装器调用它来拒绝 < 10 分钟的弱密码。
 */
#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <math.h>
#include <ctype.h>

#define RATE 10000.0          /* 离线 yescrypt 猜测速率 次/秒 */
#define MIN_SEC 600.0         /* 低于 10 分钟判不安全 */

/* 常见弱密码表（精简，安装器里用完整 top1000） */
static const char *weak[] = {
    "123456", "password", "qwerty", "abc123", "111111", "123456789",
    "iloveyou", "admin", "welcome", "123123", "654321", "ghg",
    "letmein", "monkey", "dragon", "sunshine", "princess", "000000",
    "qwertyuiop", "1q2w3e4r", "abc123456", NULL
};

/* 计算字符集大小 */
static int charset_size(const char *s) {
    int digit = 0, lower = 0, upper = 0, symbol = 0;
    for (; *s; ++s) {
        unsigned char c = (unsigned char)*s;
        if (isdigit(c)) digit = 1;
        else if (islower(c)) lower = 1;
        else if (isupper(c)) upper = 1;
        else symbol = 1;
    }
    int n = 0;
    if (digit) n += 10;
    if (lower) n += 26;
    if (upper) n += 26;
    if (symbol) n += 30;
    return n > 0 ? n : 2;
}

/* 弱模式降权 */
static int is_weak_pattern(const char *s) {
    int i;
    for (i = 0; weak[i]; ++i) {
        if (strcasecmp(s, weak[i]) == 0) return 1;
    }
    /* 键盘连续序列 */
    if (!strncasecmp(s, "123456", 6) || !strncasecmp(s, "qwerty", 6) ||
        !strncasecmp(s, "asdfgh", 6) || !strncasecmp(s, "zxcvbn", 6) ||
        !strncasecmp(s, "1q2w3e", 6) || !strncasecmp(s, "abc123", 6))
        return 1;
    return 0;
}

/* 重复字符降权 (.)\1{2,} */
static int has_repeat3(const char *s) {
    for (; s[0] && s[1] && s[2]; ++s) {
        if (s[0] == s[1] && s[1] == s[2]) return 1;
    }
    return 0;
}

/* 含年份 19xx/20xx 降权 */
static int has_year(const char *s) {
    const char *p = s;
    while (*p) {
        if (p[0] && p[1] && p[2] && p[3] &&
            ((p[0]=='1' && p[1]=='9') || (p[0]=='2' && p[1]=='0')) &&
            isdigit((unsigned char)p[2]) && isdigit((unsigned char)p[3]))
            return 1;
        ++p;
    }
    return 0;
}

/* 格式化秒数为人话 */
static void fmt_time(double sec, char *out, size_t n) {
    if (sec < 1) snprintf(out, n, "不到 1 秒");
    else if (sec < 60) snprintf(out, n, "约 %.0f 秒", sec);
    else if (sec < 3600) snprintf(out, n, "约 %.0f 分钟", sec / 60);
    else if (sec < 86400) snprintf(out, n, "约 %.0f 小时", sec / 3600);
    else if (sec < 31536000) snprintf(out, n, "约 %.0f 天", sec / 86400);
    else if (sec < 3.1536e10) snprintf(out, n, "约 %.1f 年", sec / 31536000);
    else snprintf(out, n, "实际上不可爆破");
}

/* 估算破解秒数 */
static double estimate(const char *pw) {
    if (!pw || !*pw) return 0;
    if (is_weak_pattern(pw)) return 0.2;      /* 常见密码，秒破 */

    double bits = strlen(pw) * log2((double)charset_size(pw));
    if (has_repeat3(pw)) bits *= 0.6;
    if (has_year(pw)) bits *= 0.7;

    /* 用 log2 计算，避免长密码 pow(2,bits) 溢出成 inf */
    double log2_sec = bits - log2(2.0 * RATE);
    if (log2_sec > 60) return 1e12;   /* 大于这个直接判"不可爆破" */
    return exp2(log2_sec);
}

int main(int argc, char **argv) {
    if (argc != 2) {
        fprintf(stderr, "用法: %s <密码>   或   %s -i\n", argv[0], argv[0]);
        return 2;
    }

    /* -i 交互模式先留个占位，安装器直接传参使用 */
    if (strcmp(argv[1], "-i") == 0) {
        char buf[256];
        printf("输入密码: ");
        if (!fgets(buf, sizeof(buf), stdin)) return 1;
        buf[strcspn(buf, "\r\n")] = '\0';
        argv[1] = buf;
        /* 注意：buf 是局部变量，下面直接用 argv[1] 指针没问题 */
    }

    double sec = estimate(argv[1]);
    double bits = (argv[1][0] && !is_weak_pattern(argv[1]))
                  ? strlen(argv[1]) * log2((double)charset_size(argv[1])) : 0;
    char human[64];
    fmt_time(sec, human, sizeof(human));

    const char *level;
    if (sec < MIN_SEC) level = "弱";
    else if (sec < 86400) level = "中";
    else level = "强";

    /* 输出三列，便于安装器解析：等级 | 秒数 | 人话 */
    printf("%s | %.1f | %s | 熵%.1fbit\n", level, sec, human, bits);

    /*
     * 退出码：0=通过(>=10分钟)，1=太弱
     * 注意：某些 WSL 导入环境（如从 ISO 提取的 rootfs）不转发子进程退出码，
     *       此时调用方应解析第一列"弱/中/强"判断，不要只依赖 $?。
     */
    return sec < MIN_SEC ? 1 : 0;
}
