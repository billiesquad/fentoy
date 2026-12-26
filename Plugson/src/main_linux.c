#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
#include <ctype.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <sys/types.h>
#include <linux/limits.h>
#include <fentoy_define.h>
#include <fentoy_util.h>
#include <fentoy_json.h>
#include <fentoy_disk.h>
#include <fentoy_http.h>

char g_log_file[MAX_PATH];
char g_cur_dir[MAX_PATH];
char g_fentoy_dir[MAX_PATH];

int fentoy_log_init(void);
void fentoy_log_exit(void);

void fentoy_signal_stop(int sig)
{
    vlog("fentoy server exit due to signal ...\n");
    printf("fentoy server exit ...\n");
    
    fentoy_http_stop();
    fentoy_http_exit();
#ifndef FENTOY_SIM    
    fentoy_www_exit();
#endif
    fentoy_disk_exit();
    fentoy_log_exit();
    exit(0);
}

int main(int argc, char **argv)
{
    int rc;
    const char *ip = "127.0.0.1";
    const char *port = "24681";

    if (argc != 9)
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

    strlcpy(g_fentoy_dir, argv[3]);
    scnprintf(g_log_file, sizeof(g_log_file), "%s/%s", g_fentoy_dir, LOG_FILE);
    fentoy_log_init();

    getcwd(g_cur_dir, MAX_PATH);

    if (!fentoy_is_directory_exist("./fentoy"))
    {
        printf("%s/fentoy directory does not exist\n", g_cur_dir);
        return 1;
    }

    fentoy_get_disk_info(argv);    

    vlog("===============================================\n");
    vlog("===== Fentoy Plugson %s:%s =====\n", ip, port);
    vlog("===============================================\n");

    fentoy_disk_init();
#ifndef FENTOY_SIM
    rc = fentoy_www_init();
    if (rc)
	{
		printf("Failed to init web data, check log for details.\n");
		fentoy_disk_exit();
		fentoy_log_exit();
		return 1;
	}
#endif
    fentoy_http_init();
    
    rc = fentoy_http_start(ip, port);
    if (rc)
    {
        printf("Fentoy failed to start http server, check ./fentoy/plugson.log for detail\n");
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

