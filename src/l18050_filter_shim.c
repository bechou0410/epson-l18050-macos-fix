/*
 * l18050_filter_shim.c
 *
 * Non-destructive CUPS filter wrapper for Epson ET-18100 / L18050 Series on macOS.
 * Fixes:
 *   1. CorelDRAW (and non-PDE apps) print settings reverted to Plain Paper / Normal:
 *      Translates standard CUPS PPD options (MediaType, cupsPrintQuality, InputSlot,
 *      Resolution, ColorModel) into Epson internal EPIJ_* options whenever EPIJ_Medi
 *      is absent from argv[5].
 *   2. macOS vs Windows color quality discrepancy:
 *      - Prevents CorelDRAW's hardcoded AP_ColorMatchingMode=AP_ApplicationColorMatching
 *        from forcing Epson LUT=06 (AdobeRGB) on raw sRGB output without an ICC profile;
 *        routes CorelDRAW sRGB output to L18050 native EPSON Vivid (LUT=05 Matte/Photo,
 *        LUT=0x13 Plain, Gamma 2.2) or pure No Color Adjustment (LUT=04) when the user
 *        selects an App-ICC Paper Source (Standard_ICC / Borderless_ICC).
 *      - Guards PDE apps (Preview/Photoshop/Safari) against legacy saved presets that
 *        send APCustomColorMatchingProfile=GenericRGB (which cgpdftoraster rejects to
 *        sRGB) together with EPIJ_CMat=1 (PhotoEnhance, expecting AdobeRGB LUT=06).
 *      - Guards against Plain-paper Vivid LUT (EPIJ_CCor=12) on Matte/Photo papers.
 *
 * Preserves argv[0] (the CUPS queue name required by Epson CDataManager::GetQueueName)
 * and uses _NSGetExecutablePath() to dispatch to Epson's unmodified signed binary.
 */

#define _PPD_DEPRECATED
#include <cups/cups.h>
#include <cups/ppd.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <unistd.h>
#include <limits.h>

#define REAL_PDFTOPDF2 \
    "/Library/Printers/EPSON/InkjetPrinter2/Filter/pdftopdf2.app/Contents/MacOS/pdftopdf2"
#define REAL_RASTERTOESCP \
    "/Library/Printers/EPSON/InkjetPrinter2/Filter/rastertoescpII.app/Contents/MacOS/rastertoescpII"

typedef struct {
    int media_id;
    int profile_spec;
    int is_photo_or_matte; /* 1 -> EPIJ_CCor=3 (LUT 5), 0 -> EPIJ_CCor=12 (LUT 19) */
    int q_draft;
    const char *res_draft;
    int q_normal;
    const char *res_normal;
    int q_high;
    const char *res_high;
} MediaSpec;

static const MediaSpec kMediaTable[] = {
    /* id,  prof, photo, draft, res_d,        normal, res_n,        high, res_h */
    {   0,     1,     0,   302, "180x180dpi",    303, "360x360dpi",  304, "720x720dpi" }, /* Plain paper */
    { 142,     1,     0,   302, "180x180dpi",    303, "360x360dpi",  304, "720x720dpi" }, /* Letterhead */
    {  93,     1,     0,   303, "360x360dpi",    303, "360x360dpi",  304, "720x720dpi" }, /* Envelope */
    {   2,     6,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Photo Quality Ink Jet */
    {  12,     7,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Epson Matte */
    {  92,     2,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Epson Ultra Glossy */
    {  13,     3,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Epson Premium Glossy */
    {  15,     4,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Epson Premium Semigloss */
    { 145,     5,     1,   305, "720x720dpi",    305, "720x720dpi",  306, "720x720dpi" }, /* Photo Paper Glossy */
    {  75,     1,     1,   305, "720x720dpi",    305, "720x720dpi",  305, "720x720dpi" }, /* Epson Photo Stickers */
    {  26,     1,     1,   306, "720x720dpi",    306, "720x720dpi",  306, "720x720dpi" }, /* Disc Label */
    { 198,     1,     1,   302, "720x720dpi",    306, "720x720dpi",  306, "720x720dpi" }, /* PVC ID Card (Borders) */
    { 199,     1,     1,   302, "720x720dpi",    306, "720x720dpi",  306, "720x720dpi" }, /* PVC ID Card (Borderless) */
};

static const MediaSpec *find_media(int media_id) {
    size_t n = sizeof(kMediaTable) / sizeof(kMediaTable[0]);
    for (size_t i = 0; i < n; i++) {
        if (kMediaTable[i].media_id == media_id) {
            return &kMediaTable[i];
        }
    }
    return &kMediaTable[0]; /* Plain paper fallback */
}

/* Parse MediaType string (either Epson numeric ID or common friendly name). */
static int parse_media_type(const char *val) {
    if (!val || !*val) return 0;
    char *end = NULL;
    long v = strtol(val, &end, 10);
    if (end && *end == '\0') {
        return find_media((int)v)->media_id;
    }
    if (strcasestr(val, "matte")) return 12;
    if (strcasestr(val, "ultra")) return 92;
    if (strcasestr(val, "semigloss")) return 15;
    if (strcasestr(val, "premium")) return 13;
    if (strcasestr(val, "sticker")) return 75;
    if (strcasestr(val, "quality")) return 2;
    if (strcasestr(val, "glossy")) return 145;
    if (strcasestr(val, "letterhead")) return 142;
    if (strcasestr(val, "envelope")) return 93;
    if (strcasestr(val, "disc") || strcasestr(val, "cd")) return 26;
    if (strcasestr(val, "pvc")) return strcasestr(val, "borderless") ? 199 : 198;
    return 0;
}

/* Return explicit CUPS job option if present, else fall back to PPD *Default choice. */
static const char *get_opt_or_ppd(const char *name, int num_opts, cups_option_t *opts, ppd_file_t *ppd) {
    const char *v = cupsGetOption(name, num_opts, opts);
    if (v && *v) return v;
    if (ppd) {
        ppd_choice_t *ch = ppdFindMarkedChoice(ppd, name);
        if (ch && ch->choice[0]) return ch->choice;
    }
    return NULL;
}

/* Determine quality tier: 0 = Draft, 1 = Normal, 2 = High. */
static int determine_quality_tier(int num_opts, cups_option_t *opts, ppd_file_t *ppd, const MediaSpec *ms) {
    const char *cpq = cupsGetOption("cupsPrintQuality", num_opts, opts);
    if (!cpq || !*cpq) cpq = cupsGetOption("print-quality", num_opts, opts);
    if ((!cpq || !*cpq) && ppd) {
        ppd_choice_t *ch = ppdFindMarkedChoice(ppd, "cupsPrintQuality");
        if (ch && ch->choice[0]) cpq = ch->choice;
    }
    if (cpq && *cpq) {
        if (strcasecmp(cpq, "Draft") == 0 || strcmp(cpq, "3") == 0 || strcasecmp(cpq, "Low") == 0)
            return 0;
        if (strcasecmp(cpq, "High") == 0 || strcmp(cpq, "5") == 0 || strcasecmp(cpq, "Best") == 0)
            return 2;
        if (strcasecmp(cpq, "Normal") == 0 || strcmp(cpq, "4") == 0 || strcasecmp(cpq, "Standard") == 0)
            return 1;
    }
    /* Fallback: infer from Resolution only when neither argv[5] nor PPD defines cupsPrintQuality. */
    const char *res = get_opt_or_ppd("Resolution", num_opts, opts, ppd);
    if (res && *res) {
        if (strstr(res, "180")) return 0;
        if (strstr(res, "720")) return 2;
        if (strstr(res, "360")) return ms->is_photo_or_matte ? 1 : 1;
    }
    return 1; /* Normal */
}

/* Serialize CUPS options array back to a single argv[5] string with proper quoting. */
static char *serialize_options(int num_opts, cups_option_t *opts) {
    size_t cap = 4096;
    size_t len = 0;
    char *buf = (char *)malloc(cap);
    if (!buf) return NULL;
    buf[0] = '\0';

    for (int i = 0; i < num_opts; i++) {
        const char *k = opts[i].name;
        const char *v = opts[i].value ? opts[i].value : "";
        int needs_quote = 0;
        for (const char *p = v; *p; p++) {
            if (*p == ' ' || *p == '\t' || *p == '\'' || *p == '"' || *p == '\\') {
                needs_quote = 1;
                break;
            }
        }
        size_t need = strlen(k) + strlen(v) * 2 + 8;
        if (len + need >= cap) {
            while (len + need >= cap) cap *= 2;
            char *nb = (char *)realloc(buf, cap);
            if (!nb) { free(buf); return NULL; }
            buf = nb;
        }
        if (len > 0) buf[len++] = ' ';
        size_t kl = strlen(k);
        memcpy(buf + len, k, kl);
        len += kl;
        if (*v) {
            buf[len++] = '=';
            if (needs_quote) buf[len++] = '"';
            for (const char *p = v; *p; p++) {
                if (needs_quote && (*p == '"' || *p == '\\')) {
                    buf[len++] = '\\';
                }
                buf[len++] = *p;
            }
            if (needs_quote) buf[len++] = '"';
        }
        buf[len] = '\0';
    }
    return buf;
}

int main(int argc, char *argv[]) {
    /* Identify whether we are pdftopdf2_l18050fix or rastertoescpII_l18050fix
     * using our actual executable path (NOT argv[0], which CUPS sets to queue name). */
    char exe_path[PATH_MAX];
    uint32_t exe_sz = sizeof(exe_path);
    int is_pdftopdf = 0;
    if (_NSGetExecutablePath(exe_path, &exe_sz) == 0) {
        if (strstr(exe_path, "pdftopdf") != NULL) {
            is_pdftopdf = 1;
        }
    }

    const char *target = getenv("L18050_SHIM_TARGET");
    if (!target || !*target) {
        target = is_pdftopdf ? REAL_PDFTOPDF2 : REAL_RASTERTOESCP;
    }

    /* CUPS filter convention: argv[0]=queue, [1]=job, [2]=user, [3]=title, [4]=copies, [5]=options, [6]=file(opt) */
    if (argc < 6) {
        execv(target, argv);
        perror("l18050_filter_shim: execv");
        return 1;
    }

    cups_option_t *opts = NULL;
    int num_opts = cupsParseOptions(argv[5], 0, &opts);

    const char *epij_medi = cupsGetOption("EPIJ_Medi", num_opts, opts);

    if (!epij_medi || !*epij_medi) {
        /* =========================================================================
         * PATH 1: Non-PDE application (CorelDRAW, lp, etc.)
         * Translate standard CUPS options (or PPD *Default values when omitted)
         * into Epson EPIJ_* internal options.
         * ========================================================================= */
        ppd_file_t *ppd = NULL;
        const char *ppd_env = getenv("PPD");
        if (ppd_env && *ppd_env) {
            ppd = ppdOpenFile(ppd_env);
            if (ppd) ppdMarkDefaults(ppd);
        }

        const char *media_opt = get_opt_or_ppd("MediaType", num_opts, opts, ppd);
        int media_id = parse_media_type(media_opt);
        const MediaSpec *ms = find_media(media_id);

        int qtier = determine_quality_tier(num_opts, opts, ppd, ms);
        int epij_qual = (qtier == 0) ? ms->q_draft : (qtier == 2 ? ms->q_high : ms->q_normal);
        const char *res_str = (qtier == 0) ? ms->res_draft : (qtier == 2 ? ms->res_high : ms->res_normal);

        /* Respect InputSlot (Standard / Borderless / CDDVD + color mode suffixes _PE / _Std / _ICC) */
        const char *slot = get_opt_or_ppd("InputSlot", num_opts, opts, ppd);
        int psrc = 2;
        int bdls = 0;
        /* color_mode: 0 = EPSON Vivid (default sRGB match), 1 = PhotoEnhance (APF),
         *             2 = EPSON Standard (neutral sRGB), 3 = App ICC / No Color Adj (LUT 04) */
        int color_mode = 0;
        if (slot && *slot) {
            if (strcasestr(slot, "borderless") != NULL) {
                psrc = 3;
                bdls = 1;
            } else if (strcasestr(slot, "cd") != NULL || strcasestr(slot, "disc") != NULL ||
                       strcasestr(slot, "dvd") != NULL || strcasestr(slot, "pvc") != NULL) {
                psrc = 25;
                bdls = 0;
            }
            if (strcasestr(slot, "_icc") != NULL || strcasestr(slot, "nca") != NULL) {
                color_mode = 3;
            } else if (strcasestr(slot, "_pe") != NULL || strcasestr(slot, "photoenhance") != NULL) {
                color_mode = 1;
            } else if (strcasestr(slot, "_std") != NULL) {
                color_mode = 2;
            }
        }
        /* Disc / PVC media require tray 25 */
        if (media_id == 26 || media_id == 198 || media_id == 199) {
            psrc = 25;
            bdls = 0;
        }
        /* Borderless PageSize (*.NMgn) also implies psrc=3, bdls=1 */
        const char *psize = cupsGetOption("PageSize", num_opts, opts);
        if (!psize || !*psize) psize = cupsGetOption("media", num_opts, opts);
        if (!psize || !*psize) psize = get_opt_or_ppd("PageSize", num_opts, opts, ppd);
        if (psize && strstr(psize, ".NMgn") != NULL && psrc == 2) {
            psrc = 3;
            bdls = 1;
        }

        /* ColorModel (RGB vs Mono/Gray) */
        const char *cm = get_opt_or_ppd("ColorModel", num_opts, opts, ppd);
        int is_mono = (cm && (strcasecmp(cm, "Mono") == 0 || strcasecmp(cm, "Gray") == 0 ||
                              strcasecmp(cm, "Grayscale") == 0));

        const char *cpq_log = get_opt_or_ppd("cupsPrintQuality", num_opts, opts, ppd);
        if (!cpq_log || !*cpq_log) cpq_log = cupsGetOption("print-quality", num_opts, opts);
        char media_log_buf[64], cpq_log_buf[64], slot_log_buf[64];
        snprintf(media_log_buf, sizeof(media_log_buf), "%s", media_opt ? media_opt : "(default)");
        snprintf(cpq_log_buf, sizeof(cpq_log_buf), "%s", cpq_log ? cpq_log : "(default)");
        snprintf(slot_log_buf, sizeof(slot_log_buf), "%s", slot ? slot : "(default)");

        /* Read extended Windows-equivalent PPD defaults before closing PPD */
        const char *ext_keys[] = {
            "EPIJ_Gamm", "EPIJ_OPT_Bi_D", "EPIJ_Hori",
            "EPIJ_Silt", "EPIJ_BSSv", "EPIJ_PGEx", "EPIJ_RmMg"
        };
        const char *ext_fallbacks[] = { "0", "1", "0", "0", "0", "0", "0" };
        char ext_vals[7][16];
        for (int i = 0; i < 7; i++) {
            const char *ev = get_opt_or_ppd(ext_keys[i], num_opts, opts, ppd);
            snprintf(ext_vals[i], sizeof(ext_vals[i]), "%s", (ev && *ev) ? ev : ext_fallbacks[i]);
        }
        if (ppd) ppdClose(ppd);

        char buf[32];
        snprintf(buf, sizeof(buf), "%d", media_id);
        num_opts = cupsAddOption("EPIJ_Medi", buf, num_opts, &opts);

        snprintf(buf, sizeof(buf), "%d", epij_qual);
        num_opts = cupsAddOption("EPIJ_Qual", buf, num_opts, &opts);
        num_opts = cupsAddOption("EPIJ_Mode", "3", num_opts, &opts); /* Custom mode */
        num_opts = cupsAddOption("Resolution", res_str, num_opts, &opts);

        snprintf(buf, sizeof(buf), "%d", psrc);
        num_opts = cupsAddOption("EPIJ_PSrc", buf, num_opts, &opts);
        snprintf(buf, sizeof(buf), "%d", bdls);
        num_opts = cupsAddOption("EPIJ_Bdls", buf, num_opts, &opts);

        num_opts = cupsAddOption("EPIJ_Ink_", is_mono ? "0" : "1", num_opts, &opts);
        snprintf(buf, sizeof(buf), "%d", is_mono ? 0 : ms->profile_spec);
        num_opts = cupsAddOption("EPIJProfileSpec", buf, num_opts, &opts);

        /* Honor explicit user EPIJ_OSColMat=2 or EPIJ_CMat=3 if supplied */
        const char *orig_oscm = cupsGetOption("EPIJ_OSColMat", num_opts, opts);
        const char *orig_cmat = cupsGetOption("EPIJ_CMat", num_opts, opts);
        if ((orig_oscm && strcmp(orig_oscm, "2") == 0) ||
            (orig_cmat && strcmp(orig_cmat, "3") == 0)) {
            color_mode = 3;
        }

        for (int i = 0; i < 7; i++) {
            num_opts = cupsAddOption(ext_keys[i], ext_vals[i], num_opts, &opts);
        }
        num_opts = cupsAddOption("EPIJ_SCF_", "0", num_opts, &opts); /* No lossy color smoothing */
        num_opts = cupsAddOption("EPIJ_HdofClSp", "0", num_opts, &opts); /* No GenericRGB */

        const char *color_label = "EPSONVivid";
        if (color_mode == 3) {
            /* User chose App-ICC / No Color Adjustment (LUT=04) */
            num_opts = cupsAddOption("EPIJ_OSColMat", "2", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CMat", "3", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CCor", "12", num_opts, &opts);
            color_label = "NoColorAdj(LUT04)";
        } else if (color_mode == 1 && !is_mono) {
            /* User chose PhotoEnhance (APF in pdftopdf2 + LUT=06) */
            num_opts = cupsAddOption("EPIJ_OSColMat", "1", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CMat", "1", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CCor", ms->is_photo_or_matte ? "3" : "12", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_ATon", "7", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_AFil", "1", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_AGai", "1", num_opts, &opts);
            num_opts = cupsAddOption("AP_ColorMatchingMode", "AP_VendorColorMatching", num_opts, &opts);
            num_opts = cupsAddOption("APCustomColorMatchingProfile", "sRGB", num_opts, &opts);
            color_label = "PhotoEnhance(APF+LUT06)";
        } else if (color_mode == 2 && !is_mono) {
            /* User chose EPSON Standard (neutral sRGB, LUT=00) */
            num_opts = cupsAddOption("EPIJ_OSColMat", "1", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CMat", "0", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CCor", "4", num_opts, &opts);
            num_opts = cupsAddOption("AP_ColorMatchingMode", "AP_VendorColorMatching", num_opts, &opts);
            num_opts = cupsAddOption("APCustomColorMatchingProfile", "sRGB", num_opts, &opts);
            color_label = "EPSONStandard(LUT00)";
        } else {
            /* Default CorelDRAW / non-PDE path: cgpdftoraster outputs sRGB pixels,
             * so configure Epson driver for EPSON Vivid sRGB (LUT=05 Matte/Photo,
             * LUT=19 Plain) and replace AP_ApplicationColorMatching with
             * AP_VendorColorMatching so EPConvertManager does not force LUT=06. */
            num_opts = cupsAddOption("EPIJ_OSColMat", "1", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CMat", "0", num_opts, &opts);
            num_opts = cupsAddOption("EPIJ_CCor", ms->is_photo_or_matte ? "3" : "12", num_opts, &opts);
            num_opts = cupsAddOption("AP_ColorMatchingMode", "AP_VendorColorMatching", num_opts, &opts);
            num_opts = cupsAddOption("APCustomColorMatchingProfile", "sRGB", num_opts, &opts);
            color_label = ms->is_photo_or_matte ? "EPSONVividPhoto(LUT05)" : "EPSONVividPlain(LUT19)";
        }

        fprintf(stderr,
                "DEBUG: l18050_filter_shim (%s): translated non-PDE job: MediaType=%s Quality=%s InputSlot=%s -> "
                "EPIJ_Medi=%d EPIJ_Qual=%d Res=%s EPIJ_PSrc=%d EPIJ_Bdls=%d EPIJProfileSpec=%d color=%s\n",
                is_pdftopdf ? "pdftopdf2" : "rastertoescpII",
                media_log_buf,
                cpq_log_buf,
                slot_log_buf,
                media_id, epij_qual, res_str, psrc, bdls, is_mono ? 0 : ms->profile_spec,
                color_label);
    } else {
        /* =========================================================================
         * PATH 2: PDE application (Preview, Photoshop, Safari, Photos)
         * Preserve all user EPIJ_* settings; only guard against proven mismatch bugs.
         * ========================================================================= */
        int media_id = parse_media_type(epij_medi);
        const MediaSpec *ms = find_media(media_id);
        const char *cmat = cupsGetOption("EPIJ_CMat", num_opts, opts);
        const char *ccor = cupsGetOption("EPIJ_CCor", num_opts, opts);
        const char *prof = cupsGetOption("APCustomColorMatchingProfile", num_opts, opts);
        const char *oscm = cupsGetOption("EPIJ_OSColMat", num_opts, opts);

        int is_vendor = (!oscm || strcmp(oscm, "1") == 0);

        /* Guard 1: If a legacy saved preset requests PhotoEnhance (EPIJ_CMat=1) or
         * Adobe RGB (EPIJ_CCor=6) while handing off GenericRGB/sRGB instead of AdobeRGB,
         * cgpdftoraster produced sRGB pixels (NOT AdobeRGB). Prevent feeding sRGB into
         * AdobeRGB LUT=06 in rastertoescpII by matching LUT to sRGB EPSON Vivid. */
        if (!is_pdftopdf && is_vendor &&
            ((cmat && strcmp(cmat, "1") == 0) || (ccor && strcmp(ccor, "6") == 0))) {
            int handoff_is_adobergb = (prof && strcasecmp(prof, "AdobeRGB") == 0);
            if (!handoff_is_adobergb) {
                num_opts = cupsAddOption("EPIJ_CMat", "0", num_opts, &opts);
                num_opts = cupsAddOption("EPIJ_CCor", ms->is_photo_or_matte ? "3" : "12", num_opts, &opts);
                fprintf(stderr,
                        "DEBUG: l18050_filter_shim (rastertoescpII): prevented sRGB->AdobeRGB(LUT06) "
                        "mismatch for legacy GenericRGB/sRGB handoff; using EPSON Vivid LUT.\n");
            }
        }

        /* Guard 2: On Matte/Photo papers in Manual Settings (EPIJ_CMat=0), ensure
         * EPIJ_CCor is not stuck on Plain-paper 12 (LUT=19) when Vivid is expected. */
        if (is_vendor && (!cmat || strcmp(cmat, "0") == 0) &&
            ccor && strcmp(ccor, "12") == 0 && ms->is_photo_or_matte) {
            num_opts = cupsAddOption("EPIJ_CCor", "3", num_opts, &opts);
            fprintf(stderr,
                    "DEBUG: l18050_filter_shim (%s): corrected EPIJ_CCor 12->3 for photo/matte media %d\n",
                    is_pdftopdf ? "pdftopdf2" : "rastertoescpII", media_id);
        }
    }

    char *new_opt_str = serialize_options(num_opts, opts);
    cupsFreeOptions(num_opts, opts);
    if (!new_opt_str) {
        execv(target, argv);
        perror("l18050_filter_shim: execv");
        return 1;
    }

    char **new_argv = (char **)malloc((size_t)(argc + 1) * sizeof(char *));
    if (!new_argv) {
        free(new_opt_str);
        execv(target, argv);
        return 1;
    }
    for (int i = 0; i < argc; i++) {
        new_argv[i] = (i == 5) ? new_opt_str : argv[i];
    }
    new_argv[argc] = NULL;

    execv(target, new_argv);
    perror("l18050_filter_shim: execv target failed");
    free(new_argv);
    free(new_opt_str);
    return 1;
}
