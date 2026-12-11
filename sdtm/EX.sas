/*===================================================================
 Program      : ex.sas
 Study        : STUDY01
 Purpose      : Create the SDTM Exposure (EX) domain
                from raw clinical trial data.
 Domain       : EX - Exposure
 Input        : RAW.RAW_EX
 Output       : SDTM.EX
 Standard     : Based on CDISC SDTMIG v3.4
 Method       : Map treatment exposure records and derive exposure dates
                and study days and reference dates.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Correct EXTRT length */
data RAW_EX_FIXED;
    length EXTRT $20;
    set raw.RAW_EX;
    
    if strip(EXTRT) = 'Placeb' then EXTRT = 'Placebo';
run;
/* Verify treatment values */
proc freq data=RAW_EX_FIXED;
    tables EXTRT / missing;
run;

/* Step 1: Create SDTM EX */
proc sort data=RAW_EX_FIXED out=EX_SORTED;
    by STUDYID USUBJID EXSTDTC EXENDTC;
run;
data SDTM.EX;
    length STUDYID $7
           DOMAIN  $2
           USUBJID $40
           EXTRT   $20
           EXDOSU  $2
           EXDOSFRM $6
           EXDOSFRQ $2
           EXROUTE $4
           EXSTDTC $10
           EXENDTC $10;
    set EX_SORTED;
    by STUDYID USUBJID;

    DOMAIN = 'EX';
    if first.USUBJID then EXSEQ = 1;
    else EXSEQ + 1;

    label
        STUDYID  = 'Study Identifier'
        DOMAIN   = 'Domain Abbreviation'
        USUBJID  = 'Unique Subject Identifier'
        EXSEQ    = 'Sequence Number'
        EXTRT    = 'Name of Treatment'
        EXDOSE   = 'Dose'
        EXDOSU   = 'Dose Units'
        EXDOSFRM = 'Dose Form'
        EXDOSFRQ = 'Dosing Frequency per Interval'
        EXROUTE  = 'Route of Administration'
        EXSTDTC  = 'Start Date/Time of Treatment'
        EXENDTC  = 'End Date/Time of Treatment';
    keep STUDYID DOMAIN USUBJID EXSEQ EXTRT EXDOSE EXDOSU EXDOSFRM
         EXDOSFRQ EXROUTE EXSTDTC EXENDTC;
run;

/* Derive RFSTDTC and RFENDTC for DM */
/* Step 1: Derive subject-level reference dates from EX */
proc sql;
    create table EX_REF as
    select
        USUBJID,
        min(EXSTDTC) as RFSTDTC length=10,
        max(EXENDTC) as RFENDTC length=10
    from SDTM.EX
    group by USUBJID;
quit;

/* Step 2: Merge reference dates into DM */
proc sort data=SDTM.DM out=dm; by USUBJID; run;
data SDTM.DM;
    merge SDTM.DM(in=a) EX_REF;
    by USUBJID;
    if a;
    label
        RFSTDTC = 'Subject Reference Start Date/Time'
        RFENDTC = 'Subject Reference End Date/Time';
run;

/* Derive EXSTDY and EXENDY */
proc sql;
    select count(*) as Total_Subjects,
           sum(missing(RFSTDTC)) as Missing_RFSTDTC
    from SDTM.DM;
quit;

/* Derive EXSTDY and EXENDY */
proc sort data=SDTM.DM(keep=USUBJID RFSTDTC) out=DM_REF;
    by USUBJID;
run;
proc sort data=SDTM.EX out=EX_SORTED;
    by USUBJID;
run;
data SDTM.EX;
    merge EX_SORTED(in=a) DM_REF;
    by USUBJID;
    if a;

    if not missing(EXSTDTC) and not missing(RFSTDTC) then
        do;
            EXSTDY = input(substr(EXSTDTC,1,10),yymmdd10.)
                   - input(substr(RFSTDTC,1,10),yymmdd10.);
            if EXSTDY >= 0 then EXSTDY + 1;
        end;

    if not missing(EXENDTC) and not missing(RFSTDTC) then
        do;
            EXENDY = input(substr(EXENDTC,1,10),yymmdd10.)
                   - input(substr(RFSTDTC,1,10),yymmdd10.);
            if EXENDY >= 0 then EXENDY + 1;
        end;

    label
        EXSTDY = 'Study Day of Start of Treatment'
        EXENDY = 'Study Day of End of Treatment';
run;

*** QC ***;
/* Dataset structure */
proc contents data=SDTM.EX varnum;
run;

/* Record count and treatment distribution */
proc freq data=SDTM.EX;
    tables DOMAIN EXTRT EXDOSE EXDOSU
           EXDOSFRM EXDOSFRQ EXROUTE EXSEQ / missing;
run;

/* Date distribution */
proc freq data=SDTM.EX;
    tables EXSTDTC EXENDTC EXSTDY EXENDY/ missing;
run;

/* Record and subject counts */
proc sql;
    select count(*) as Total_Records,
           count(distinct USUBJID) as Unique_Subjects,
           count(distinct STUDYID) as Unique_Studies
    from SDTM.EX;
quit;
/* Duplicate check */
proc sql;
    select USUBJID, EXSEQ, count(*) as N
    from SDTM.EX
    group by USUBJID, EXSEQ
    having count(*) > 1;
quit;
proc means data=SDTM.EX n nmiss min max;
    var EXDOSE EXSEQ EXSTDY EXENDY;
run;
proc sql;
    select
        sum(missing(EXTRT)) as Missing_EXTRT,
        sum(missing(EXDOSE)) as Missing_EXDOSE,
        sum(missing(EXSTDTC)) as Missing_EXSTDTC,
        sum(missing(EXENDTC)) as Missing_EXENDTC,
        sum(missing(EXSTDY)) as Missing_EXSTDY,
        sum(missing(EXENDY)) as Missing_EXENDY
    from SDTM.EX;
quit;
