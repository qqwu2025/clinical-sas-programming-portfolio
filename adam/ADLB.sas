/*===================================================================
 Program      : adlb.sas
 Study        : STUDY01
 Purpose      : Create the ADaM Laboratory Analysis Dataset (ADLB)
                to support efficacy and laboratory analyses.
 Input        : SDTM.LB, ADAM.ADSL
 Output       : ADAM.ADLB
 Structure    : Basic Data Structure (BDS)
 Standard     : Based on CDISC ADaMIG v1.3
 Reference    : Statistical Analysis Plan (SAP)
 Method       : Derive analysis parameters, baseline values, changes
                from baseline, analysis visits, and analysis flags.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/*checking  SDTM.LB */
proc contents data=SDTM.LB varnum; run;
proc freq data=SDTM.LB;
 tables LBTEST*LBTESTCD*LBSTRESU VISIT/list missing; 
run;

/*   Step 1: Create baseline laboratory lookup */
/*   One baseline value per subject and parameter */
proc sql;
    create table LB_BASE as
    select USUBJID,
        LBTESTCD as PARAMCD,
        LBSTRESN as BASE
    from SDTM.LB
    where VISITNUM = 10;
quit;

/*   Step 2: Derive ADLB analysis variables */
proc sql;
    create table ADLB_TEMP as
    select
        LB.STUDYID,
        LB.USUBJID,
        LB.LBTESTCD as PARAMCD length=8,
        LB.LBTEST as PARAM length=30,
        LB.LBSTRESN as AVAL,
        LB.LBSTRESC as AVALC length=20,
        input(LB.LBDTC, yymmdd10.) as ADT format=date9.,
        LB.VISIT as AVISIT length=10,
        LB.VISITNUM as AVISITN,
        BASE.BASE,
        ADSL.TRTSDT,
        ADSL.TRT01P,
        ADSL.TRT01A
    from SDTM.LB as LB
    left join LB_BASE as BASE
        on LB.USUBJID = BASE.USUBJID and LB.LBTESTCD = BASE.PARAMCD
    left join ADAM.ADSL as ADSL
        on LB.USUBJID = ADSL.USUBJID;
quit;

/*========================================================
  Step 3: Calculate change from baseline and analysis day
========================================================*/
data ADLB_TEMP2;
    set ADLB_TEMP;
    length ABLFL ANL01FL $1;

    /* Analysis day */
    if not missing(ADT) and not missing(TRTSDT) then do;
        if ADT >= TRTSDT then ADY = ADT - TRTSDT + 1;
        else ADY = ADT - TRTSDT;
    end;

    /* Change from baseline */
    if not missing(AVAL) and not missing(BASE) then
        CHG = AVAL - BASE;

    /* Percentage change from baseline */
    if not missing(CHG) and BASE ne 0 then
        PCHG = (CHG / BASE) * 100;

    /* Baseline record flag */
    if AVISITN = 10 then ABLFL = "Y";

    /* Analysis flag: nonmissing laboratory result */
    if not missing(AVAL) then ANL01FL = "Y";
    
    label
        PARAMCD = "Parameter Code"
        PARAM   = "Parameter"
        AVAL    = "Analysis Value"
        AVALC   = "Analysis Value Character"
        ADT     = "Analysis Date"
        ADY     = "Analysis Relative Day"
        AVISIT  = "Analysis Visit"
        AVISITN = "Analysis Visit Number"
        BASE    = "Baseline Value"
        CHG     = "Change from Baseline"
        PCHG    = "Percentage Change from Baseline"
        ABLFL   = "Baseline Record Flag"
        ANL01FL = "Analysis Record Flag";
    format ADT TRTSDT date9.;
run;

/*   Step 4: Sort and assign analysis sequence */
proc sort data=ADLB_TEMP2 out=ADLB_SORT;
    by USUBJID PARAMCD AVISITN;
run;

data ADaM.ADLB;
    set ADLB_SORT;
    by USUBJID;

    if first.USUBJID then ASEQ = 0;
    ASEQ + 1;
    label ASEQ = "Analysis Sequence Number";
    drop TRTSDT;
run;

*** QC ***;
/* 1. ADLB structure and variable attributes */
proc contents data=ADaM.ADLB varnum; run;

/* 2. Record count and unique subjects */
proc sql;
    select count(*) as ADLB_Records,
        count(distinct USUBJID) as Unique_Subjects,
        count(distinct PARAMCD) as Unique_Parameters
    from ADaM.ADLB;
quit;

/* 3. Parameter and visit distribution */
proc freq data=ADaM.ADLB;
    tables PARAMCD*AVISIT / missing list;
run;

/* 4. Baseline flag validation */
proc freq data=ADaM.ADLB;
    tables PARAMCD*ABLFL / missing list;
run;

/* 5. Missing analysis values */
proc sql;
    select
        PARAMCD,
        count(*) as Total_Records,
        sum(missing(AVAL)) as Missing_AVAL,
        sum(missing(BASE)) as Missing_BASE,
        sum(missing(CHG)) as Missing_CHG,
        sum(missing(PCHG)) as Missing_PCHG
    from ADaM.ADLB
    group by PARAMCD;
quit;

/* 6. Check baseline values */
title 'baseline values';
proc print data=ADaM.ADLB(obs=15);
    where ABLFL = "Y";
    var USUBJID PARAMCD PARAM AVAL BASE CHG PCHG ADT ADY;
run;

/* 7. Check Week 24 HbA1c records */
title 'Week 24 HbA1c records';
proc print data=ADaM.ADLB(obs=15);
    where PARAMCD = "HBA1C" and AVISITN = 60;
    var USUBJID TRT01P AVAL BASE CHG PCHG ADT ADY ANL01FL;
run;

/* 8. Check duplicate subject/parameter/visit records */
proc sql;
    select USUBJID, PARAMCD, AVISITN,
        count(*) as Record_Count
    from ADaM.ADLB
    group by USUBJID, PARAMCD, AVISITN
    having count(*) > 1;
quit;


