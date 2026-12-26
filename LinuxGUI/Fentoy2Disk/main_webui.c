#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
#include <ctype.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/wait.h>
#include <sys/types.h>
#include <linux/limits.h>
#include <fentoy_define.h>
#include <fentoy_util.h>
#include <fentoy_json.h>
#include <fentoy_disk.h>
#include <fentoy_http.h>

char g_log_file[PATH_MAX];
char g_ini_file[PATH_MAX];

int fentoy_log_init(void);
void fentoy_log_exit(void);

void fentoy_signal_stop(int sig)
{
    vlog("fentoy server exit due to signal ...\n");
    printf("fentoy server exit ...\n");
    
    fentoy_http_stop();
    fentoy_http_exit();
    fentoy_disk_exit();
    fentoy_log_exit();
    exit(0);
}

int main(int argc, char **argv)
{
    int i;
    int rc;
    const char *ip = "127.0.0.1";
    const char *port = "24680";

    if (argc != 3)
    {
        printf("Invalid argc %d\n", argc);
        return 1;
    }

    if (isdigit(argv[1][0]))
    {
        ip = argv[1];
    }
    
    if (isdigit(argv[2][0]))
    {
        port = argv[2];
    }

    snprintf(g_log_file, sizeof(g_log_file), "log.txt");
    snprintf(g_ini_file, sizeof(g_ini_file), "./Fentoy2Disk.ini");
    for (i = 0; i < argc; i++)
    {
        if (argv[i] && argv[i + 1] && strcmp(argv[i], "-l") == 0)
        {
            snprintf(g_log_file, sizeof(g_log_file), "%s", argv[i + 1]);
        }
        else if (argv[i] && argv[i + 1] &&  strcmp(argv[i], "-i") == 0)
        {
            snprintf(g_ini_file, sizeof(g_ini_file), "%s", argv[i + 1]);
        }
    }

    fentoy_log_init();

    vlog("===============================================\n");
    vlog("===== Fentoy2Disk %s %s:%s =====\n", fentoy_get_local_version(), ip, port);
    vlog("===============================================\n");

    fentoy_disk_init();

    fentoy_http_init();
    
    rc = fentoy_http_start(ip, port);
    if (rc)
    {
        printf("Fentoy failed to start http server, check log.txt for detail\n");
    }
    else
    {
        signal(SIGINT, fentoy_signal_stop);
        signal(SIGTSTP, fentoy_signal_stop);
        signal(SIGQUIT, fentoy_signal_stop);
        while (1)
        {
            sleep(100);
        }
    }
    
    return 0;
}

