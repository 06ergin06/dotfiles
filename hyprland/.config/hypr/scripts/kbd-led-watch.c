// kbd-led-watch - ASUS keyboard backlight OSD tetikleyicisi
//
// Fn+F7 firmware/EC tarafından işlendiği için Hyprland'e tuş olayı gelmiyor.
// LED sürücüsünün brightness_hw_changed dosyası poll() ile donanım/yazılım
// değişimini bildiriyor; burada sürekli yoklama yapmadan sadece olayı bekliyoruz.
//
// Derleme:
//   gcc -O2 -Wall -Wextra -o ~/.local/bin/kbd-led-watch kbd-led-watch.c
//
// Çalışınca değişim olduğunda:
//   qs ipc call quickshell showKbdOsd

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/wait.h>
#include <unistd.h>

#define HW_PATH "/sys/class/leds/asus::kbd_backlight/brightness_hw_changed"
#define BR_PATH "/sys/class/leds/asus::kbd_backlight/brightness"

static int read_int(const char *path) {
    char buf[32];
    int fd = open(path, O_RDONLY);
    if (fd < 0)
        return -1;

    ssize_t n = read(fd, buf, sizeof(buf) - 1);
    close(fd);

    if (n <= 0)
        return -1;

    buf[n] = '\0';
    return atoi(buf);
}

static void show_osd(void) {
    pid_t pid = fork();
    if (pid == 0) {
        execlp("qs", "qs", "ipc", "call", "quickshell", "showKbdOsd", (char *)NULL);
        _exit(127);
    }

    if (pid > 0) {
        int status;
        waitpid(pid, &status, 0);
    }
}

int main(void) {
    // Aynı anda iki kopya çalışmasın.
    int lock = open("/tmp/kbd-led-watch.lock", O_CREAT | O_RDWR, 0600);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB) < 0)
        return 0;

    int last = read_int(BR_PATH);

    for (;;) {
        int fd = open(HW_PATH, O_RDONLY | O_NONBLOCK);
        if (fd < 0) {
            sleep(2);
            continue;
        }

        struct pollfd pfd = {.fd = fd, .events = POLLPRI};
        int r = poll(&pfd, 1, -1);
        if (r < 0) {
            close(fd);
            if (errno == EINTR)
                continue;
            sleep(1);
            continue;
        }

        // Olayı temizle.
        char tmp[16];
        (void)read(fd, tmp, sizeof(tmp));
        close(fd);

        int value = read_int(BR_PATH);
        if (value >= 0 && value != last) {
            last = value;
            show_osd();
        }

        // Aynı basışta birden fazla uevent gelebilir; OSD'yi sadece bir kez aç.
        usleep(80000);
    }
}
