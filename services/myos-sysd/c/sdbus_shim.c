#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <systemd/sd-bus.h>
#include <unistd.h>

/* Implemented in Rust (src/main.rs). Returned buffer must be freed via myos_rust_free_str. */
extern int myos_rust_get_state(const char *sender, uint64_t uid, char **out_json, char **out_err_name, char **out_err_msg);
extern int myos_rust_apply_settings(sd_bus *bus, const char *sender, uint64_t uid, const char *req_json,
                                    char **out_json, char **out_err_name, char **out_err_msg);
extern void myos_rust_free_str(char *ptr);

static volatile sig_atomic_t g_stop = 0;

static void on_signal(int sig) {
    (void)sig;
    g_stop = 1;
}

int myos_c_sethostname(const char *name, size_t len) {
    if (sethostname(name, len) < 0) {
        return -errno;
    }
    return 0;
}

int myos_c_polkit_check(sd_bus *bus, const char *sender, const char *action_id, int *out_authorized, char *err_buf, size_t err_cap) {
    sd_bus_error err = SD_BUS_ERROR_NULL;
    sd_bus_message *reply = NULL;
    int r = 0;
    int authorized = 0;
    int challenge = 0;

    if (!bus || !sender || !action_id || !out_authorized) {
        return -EINVAL;
    }
    *out_authorized = 0;

    r = sd_bus_call_method(
        bus,
        "org.freedesktop.PolicyKit1",
        "/org/freedesktop/PolicyKit1/Authority",
        "org.freedesktop.PolicyKit1.Authority",
        "CheckAuthorization",
        &err,
        &reply,
        "(sa{sv})sa{ss}us",
        "system-bus-name",
        1, "name", "s", sender,
        action_id,
        0,
        0U,
        ""
    );
    if (r < 0) {
        if (err_buf && err_cap > 0) {
            snprintf(err_buf, err_cap, "%s: %s",
                     err.name ? err.name : "polkit.error",
                     err.message ? err.message : strerror(-r));
        }
        goto finish;
    }

    r = sd_bus_message_enter_container(reply, 'r', "bba{ss}");
    if (r < 0) {
        if (err_buf && err_cap > 0) snprintf(err_buf, err_cap, "unexpected polkit reply container");
        goto finish;
    }
    r = sd_bus_message_read(reply, "bb", &authorized, &challenge);
    if (r < 0) {
        if (err_buf && err_cap > 0) snprintf(err_buf, err_cap, "failed reading polkit reply");
        goto finish;
    }
    *out_authorized = authorized ? 1 : 0;
    if (!authorized && err_buf && err_cap > 0) {
        snprintf(err_buf, err_cap, "polkit denied (authorized=%d, challenge=%d)", authorized, challenge);
    }
    r = 0;

finish:
    sd_bus_error_free(&err);
    sd_bus_message_unref(reply);
    return r;
}

static int query_sender_uid(sd_bus_message *m, const char **out_sender, uint64_t *out_uid) {
    const char *sender = sd_bus_message_get_sender(m);
    sd_bus_creds *creds = NULL;
    uid_t uid = (uid_t)-1;
    int r;

    *out_sender = sender ? sender : "";
    *out_uid = UINT64_MAX;
    r = sd_bus_query_sender_creds(m, SD_BUS_CREDS_EUID, &creds);
    if (r >= 0 && creds) {
        if (sd_bus_creds_get_euid(creds, &uid) >= 0) {
            *out_uid = (uint64_t)uid;
        }
        sd_bus_creds_unref(creds);
    }
    return 0;
}

static int finish_rust_call(sd_bus_message *m, sd_bus_error *ret_error, int rc,
                            char *out_json, char *err_name, char *err_msg) {
    int r;
    if (rc == 0 && out_json) {
        r = sd_bus_reply_method_return(m, "s", out_json);
    } else {
        sd_bus_error_set(
            ret_error,
            (err_name && err_name[0]) ? err_name : "org.myos.System1.Error.Internal",
            (err_msg && err_msg[0]) ? err_msg : "internal daemon error"
        );
        r = -EINVAL;
    }
    if (out_json) myos_rust_free_str(out_json);
    if (err_name) myos_rust_free_str(err_name);
    if (err_msg) myos_rust_free_str(err_msg);
    return r;
}

static int handle_get_state(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    (void)userdata;
    const char *sender = NULL;
    uint64_t uid = UINT64_MAX;
    char *out_json = NULL, *err_name = NULL, *err_msg = NULL;
    int rc;

    query_sender_uid(m, &sender, &uid);
    rc = myos_rust_get_state(sender, uid, &out_json, &err_name, &err_msg);
    return finish_rust_call(m, ret_error, rc, out_json, err_name, err_msg);
}

static int handle_apply_settings(sd_bus_message *m, void *userdata, sd_bus_error *ret_error) {
    sd_bus *bus = (sd_bus *)userdata;
    const char *req_json = NULL;
    const char *sender = NULL;
    uint64_t uid = UINT64_MAX;
    char *out_json = NULL, *err_name = NULL, *err_msg = NULL;
    int r, rc;

    r = sd_bus_message_read(m, "s", &req_json);
    if (r < 0 || !req_json) {
        sd_bus_error_set(ret_error, "org.freedesktop.DBus.Error.InvalidArgs", "expected JSON string");
        return -EINVAL;
    }
    query_sender_uid(m, &sender, &uid);
    rc = myos_rust_apply_settings(bus, sender, uid, req_json, &out_json, &err_name, &err_msg);
    return finish_rust_call(m, ret_error, rc, out_json, err_name, err_msg);
}

static const sd_bus_vtable system1_vtable[] = {
    SD_BUS_VTABLE_START(0),
    SD_BUS_METHOD("GetState", "", "s", handle_get_state, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_METHOD("ApplySettings", "s", "s", handle_apply_settings, SD_BUS_VTABLE_UNPRIVILEGED),
    SD_BUS_VTABLE_END
};

int myos_c_run_daemon(void) {
    sd_bus *bus = NULL;
    sd_bus_slot *slot = NULL;
    int r;

    signal(SIGINT, on_signal);
    signal(SIGTERM, on_signal);

    r = sd_bus_open_system(&bus);
    if (r < 0) {
        fprintf(stderr, "myos-sysd: failed to connect to system bus: %s\n", strerror(-r));
        return r;
    }

    r = sd_bus_add_object_vtable(
        bus,
        &slot,
        "/org/myos/System1",
        "org.myos.System1",
        system1_vtable,
        bus
    );
    if (r < 0) {
        fprintf(stderr, "myos-sysd: failed to add object vtable: %s\n", strerror(-r));
        goto finish;
    }

    r = sd_bus_request_name(bus, "org.myos.System1", 0);
    if (r < 0) {
        fprintf(stderr, "myos-sysd: failed to acquire org.myos.System1: %s\n", strerror(-r));
        goto finish;
    }

    fprintf(stderr, "myos-sysd: listening on org.myos.System1\n");
    while (!g_stop) {
        r = sd_bus_process(bus, NULL);
        if (r < 0) {
            if (r == -EINTR) continue;
            fprintf(stderr, "myos-sysd: sd_bus_process error: %s\n", strerror(-r));
            break;
        }
        if (r > 0) continue;

        r = sd_bus_wait(bus, 500000ULL);
        if (r < 0 && r != -EINTR) {
            fprintf(stderr, "myos-sysd: sd_bus_wait error: %s\n", strerror(-r));
            break;
        }
    }
    r = 0;

finish:
    sd_bus_slot_unref(slot);
    sd_bus_unref(bus);
    return r;
}
