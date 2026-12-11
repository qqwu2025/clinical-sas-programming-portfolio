/*===================================================================
 Program      : advs.sas
 Study        : STUDY01
 Purpose      : Create the ADaM Vital Signs Analysis Dataset (ADVS)
                to support vital signs and safety analyses.
 Input        : SDTM.VS, ADAM.ADSL
 Output       : ADAM.ADVS
 Structure    : Basic Data Structure (BDS)
 Standard     : Based on CDISC ADaMIG v1.3
 Reference    : Statistical Analysis Plan (SAP)
 Method       : Derive analysis parameters, baseline values, changes
                from baseline, and analysis visit variables.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* step 1 Check input dataset consistency */
proc sql;
    select count(*) as Duplicate_Count
    from( select STUDYID, USUBJID from adam.adsl
        group by STUDYID, USUBJID
        having count(*) > 1
    ) as duplicates;
quit;
/* Check VS and ADSL Subject Matching*/
proc sql;
    select count(*) as Total_VS_Records,
           sum(case 
           		when missing(b.USUBJID) then 1
                else 0 end) as Unmatched_Records
    from sdtm.vs as a
    left join adam.adsl as b on a.STUDYID = b.STUDYID 
    and a.USUBJID = b.USUBJID;
quit;
title;

/*  Step 2 — Prepare SDTM.VS and ADSL */
/* Step 2A — Prepare VS */
data vs_pre;
    *length USUBJID $200;
    set sdtm.vs;
    keep STUDYID USUBJID VSSEQ VSTESTCD VSTEST VSSTRESN
         VSSTRESU VSBLFL VISIT VISITNUM VSDTC;
run;
proc sort data=vs_pre;  by STUDYID USUBJID; run;
/* Step 2B — Prepare ADSL */
data adsl_vs;
    *length USUBJID $200;
    set adam.adsl;
    keep STUDYID USUBJID SUBJID SITEID AGE AGEU SEX
         RACE TRT01P TRT01A TRTSDT TRTEDT ITTFL SAFFL;
run;
proc sort data=adsl_vs; by STUDYID USUBJID; run;

/* Step 3 — Merge and derive basic analysis variables */
data advs_pre;
    length PARAMCD $8 PARAM $60 AVALU $10 AVISIT $20 ABLFL $1
           ANL01FL $1 SRCDOM  $2 SRCVAR  $8;
    merge vs_pre(in=invs) adsl_vs(in=inadsl);
    by STUDYID USUBJID;
    if invs and inadsl;

    /* Parameter information */
    PARAMCD = VSTESTCD;
    PARAM = catx(' ', VSTEST, cats('(', VSSTRESU, ')'));
    AVALU = VSSTRESU;

    /* Analysis value */
    AVAL = VSSTRESN;

    /* Analysis date */
    ADT = input(VSDTC, ?? yymmdd10.);
    format ADT date9.;

    /* Analysis relative day */
    if nmiss(ADT, TRTSDT) = 0 then do;
        if ADT >= TRTSDT then ADY = ADT - TRTSDT + 1;
        else ADY = ADT - TRTSDT;
    end;

    /* Analysis visit */
    AVISIT  = VISIT;
    AVISITN = VISITNUM;

    /* Baseline flag */
    if AVISITN = 10 and not missing(AVAL)
       and nmiss(ADT, TRTSDT) = 0 and ADT <= TRTSDT
    then ABLFL = 'Y';

    /* Analysis record selection */
    if not missing(AVAL) and not missing(ADT) and not missing(AVISITN) 
    then ANL01FL = 'Y';

    /* Source traceability */
    SRCDOM = 'VS';
    SRCVAR = 'VSSTRESN';
    SRCSEQ = VSSEQ;
    label
        PARAMCD = "Parameter Code"
        PARAM   = "Parameter"
        AVAL    = "Analysis Value"
        AVALU   = "Analysis Value Unit"
        ADT     = "Analysis Date"
        ADY     = "Analysis Relative Day"
        AVISIT  = "Analysis Visit"
        AVISITN = "Analysis Visit (N)"
        ABLFL   = "Baseline Record Flag"
        ANL01FL = "Analysis Flag 01"
        SRCDOM  = "Source Domain"
        SRCVAR  = "Source Variable"
        SRCSEQ  = "Source Sequence Number";
run;

/* Step 4 — Derive BASE, CHG and PCHG */
/* Step 4A — Create the baseline dataset */
data vs_base;
    set advs_pre(where=(ABLFL = 'Y'));
    BASE = AVAL;
    keep STUDYID USUBJID PARAMCD BASE;
    label BASE = "Baseline Value";
run;
proc sort data=vs_base; by STUDYID USUBJID PARAMCD; run;
proc sort data=advs_pre; by STUDYID USUBJID PARAMCD; run;
/* Step 4B — Merge baseline values and derive changes */
data advs_derived;
    merge advs_pre(in=a) vs_base(in=b);
    by STUDYID USUBJID PARAMCD;
    if a;

    /* Initialize derived variables */
    CHG  = .;
    PCHG = .;

    /* Derive post-baseline changes */
    if AVISITN > 10 and nmiss(AVAL, BASE) = 0
    then do;
        CHG = AVAL - BASE;
        if BASE ne 0 then PCHG = 100 * CHG / BASE;
    end;
    label
        BASE = "Baseline Value"
        CHG  = "Change from Baseline"
        PCHG = "Percent Change from Baseline";
run;

/* Step 5 — Create the final ADAM.ADVS dataset */
proc sort data=advs_derived;
    by STUDYID USUBJID PARAMCD AVISITN ADT SRCSEQ;
run;
data adam.advs(label="Vital Signs Analysis Dataset");
    retain STUDYID USUBJID ASEQ SUBJID SITEID AGE AGEU SEX
           RACE TRT01P TRT01A TRTSDT TRTEDT ITTFL SAFFL
           PARAMCD PARAM AVAL AVALU ADT ADY AVISIT AVISITN
           ABLFL BASE CHG PCHG ANL01FL SRCDOM SRCVAR SRCSEQ;
    set advs_derived;
    by STUDYID USUBJID PARAMCD AVISITN ADT SRCSEQ;

    /* Analysis sequence number */
    if first.USUBJID then ASEQ = 0;
    ASEQ + 1;

    format ADT TRTSDT TRTEDT date9.;
    label ASEQ = "Analysis Sequence Number";

    keep STUDYID USUBJID ASEQ SUBJID SITEID AGE AGEU SEX
           RACE TRT01P TRT01A TRTSDT TRTEDT ITTFL SAFFL
           PARAMCD PARAM AVAL AVALU ADT ADY AVISIT AVISITN
           ABLFL BASE CHG PCHG ANL01FL SRCDOM SRCVAR SRCSEQ;
run;

*** QC ***;
/* Check ADVS structure and variable attributes */
proc contents data=ADaM.advs varnum; run;

/* Check derived flag distribution */
proc freq data=ADaM.advs;
    tables TRT01A ABLFL ANL01FL AVISIT*AVISITN/ missing list;
run;
/* Check Parameter information */
proc freq data=ADaM.advs;
    tables PARAMCD*PARAM*AVALU/ missing list;
run;

/*  Check analysis record uniqueness */
title "step 1A. Check ADVS Analysis Sequence Uniqueness";
proc sql;
    select count(*) as Duplicate_ASEQ
    from
    ( select STUDYID, USUBJID, ASEQ
        from adam.advs
        group by STUDYID, USUBJID, ASEQ
        having count(*) > 1
    ) as dup;
quit;
title "step 1B. Check Subject-Parameter-Visit Uniqueness";
proc sql;
    select count(*) as Duplicate_Visit
    from
    ( select STUDYID, USUBJID, PARAMCD, AVISITN
        from adam.advs
        group by STUDYID, USUBJID, PARAMCD, AVISITN
        having count(*) > 1
    ) as dup;
quit;
title;
/* step 2 — Validate baseline flag uniqueness */
/* Each subject should have exactly one baseline record for each vital signs parameter. */
title "step 2. Validate Baseline Flag Uniqueness";
proc sql;
    create table work.qc_advs_baseline as
    select STUDYID, USUBJID, PARAMCD,
           sum(case when ABLFL = 'Y' then 1 else 0
               end) as Baseline_N
    from adam.advs
    group by STUDYID, USUBJID, PARAMCD;

    select count(*) as Total_Subject_Param,
           sum(Baseline_N = 0) as Missing_Baseline,
           sum(Baseline_N > 1) as Duplicate_Baseline,
           sum(Baseline_N = 1) as Valid_Baseline
    from work.qc_advs_baseline;
quit;
title;
