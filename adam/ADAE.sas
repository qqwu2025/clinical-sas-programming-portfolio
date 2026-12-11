/*===================================================================
 Program      : adae.sas
 Study        : STUDY01
 Purpose      : Create the ADaM Adverse Events Analysis Dataset (ADAE)
                to support adverse event and safety analyses.
 Input        : SDTM.AE, ADAM.ADSL
 Output       : ADAM.ADAE
 Structure    : Occurrence Data Structure (OCCDS)
 Standard     : Based on CDISC ADaMIG v1.3 and ADaM OCCDS v1.1
 Reference    : Statistical Analysis Plan (SAP)
 Method       : Derive treatment-emergent flags, occurrence flags,
                and adverse event analysis variables.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas"; 

/* Step 1: Sort source datasets*/
proc sort data=SDTM.AE out=work.ae_s;
    by USUBJID AESTDTC AESEQ;
run;
proc sort data=ADAM.ADSL out=work.adsl_s;
    by USUBJID;
run;

/* Step 2: Merge AE with ADSL and derive analysis dates*/
data adae_base;
    merge ae_s(in=inAE) adsl_s(in=inADSL keep=USUBJID SUBJID TRT01P 
		TRT01A TRTSDT TRTEDT SAFFL);
    by USUBJID;

    /* Retain all AE records */
    if inAE;

    /* Analysis dates */
    ASTDT = input(AESTDTC, yymmdd10.);
    if not missing(AEENDTC) then AENDT = input(AEENDTC, yymmdd10.);
    else AENDT = .;

    /* Analysis study days */
    if not missing(ASTDT) and not missing(TRTSDT) then do;
        if ASTDT >= TRTSDT then ASTDY = ASTDT - TRTSDT + 1;
        else ASTDY = ASTDT - TRTSDT;
    end;
    if not missing(AENDT) and not missing(TRTSDT) then do;
        if AENDT >= TRTSDT then AENDY = AENDT - TRTSDT + 1;
        else AENDY = AENDT - TRTSDT;
    end;

    format ASTDT AENDT date9.;
    label
        TRT01P = "Planned Treatment for Period 01"
        TRT01A = "Actual Treatment for Period 01"
        ASTDT  = "Analysis Start Date"
        AENDT  = "Analysis End Date"
        ASTDY  = "Analysis Start Relative Day"
        AENDY  = "Analysis End Relative Day";
run;

/* Step 3: derive analysis sequence */;
proc sort data=adae_base; by USUBJID ASTDT AESEQ; run;
data ADAE_tmp;
    set adae_base;
    by USUBJID;

    if first.USUBJID then ASEQ=0;
    ASEQ+1;
    label ASEQ = "Analysis Sequence Number";
run;

/* Step 4: Derive Treatment-Emergent AE Flag */
data ADAE;
    set ADAE_tmp;
    
    length TRTEMFL $1;

    if not missing(ASTDT) and not missing(TRTSDT) 
    	and not missing(TRTEDT) then do;
        if TRTSDT <= ASTDT <= TRTEDT + 30 then TRTEMFL = 'Y';
        else TRTEMFL = 'N';
    end;
    else TRTEMFL = '';
    label TRTEMFL = "Treatment-Emergent Analysis Flag";
run;

/* derive occurrence flags - AOCCFL */
proc sort data=ADAE out=adae_sort;
    by USUBJID AEDECOD ASTDT AESEQ;
run;
data adae_pt;
    set adae_sort;
    by USUBJID AEDECOD;

    length AOCCFL $1;
    AOCCFL='';

    if TRTEMFL='Y' and first.AEDECOD then AOCCFL='Y';
    label AOCCFL="First Occurrence of Preferred Term";
run;
/* Derive AOCCSFL */
/* For the SOC flag, sort separately by subject and system organ class. */
proc sort data=adae_pt out=adae_soc;
    by USUBJID AEBODSYS ASTDT AESEQ;
run;
data ADaM.ADAE;
    set adae_soc;
    by USUBJID AEBODSYS;

    length AOCCSFL $1;
    AOCCSFL='';

    if TRTEMFL='Y' and first.AEBODSYS then AOCCSFL='Y';
    label AOCCSFL="First Occurrence of System Organ Class";
run;

*** QC ***;
/* Check ADAE structure and variable attributes */
proc contents data=ADaM.adae varnum; run;

/* Check 1: Number of records */
proc sql;
    select count(*) as ADAE_Records,
           count(distinct USUBJID) as Subjects
    from ADaM.ADAE;
quit;

/* Check 2: Treatment distribution */
proc freq data=ADaM.ADAE;
    tables TRT01A*SAFFL AOCCFL AOCCSFL/ missing list;
run;

/* Check 3: TRTEMFL by treatment */
proc freq data=ADAE;
    tables TRTEMFL TRT01A*TRTEMFL / missing list;
run;
/* Check 4: Missing analysis dates */
proc sql;
    select
        sum(missing(ASTDT)) as Missing_ASTDT,
        sum(missing(AENDT)) as Missing_AENDT,
        sum(missing(ASTDY)) as Missing_ASTDY,
        sum(missing(AENDY)) as Missing_AENDY
    from ADaM.ADAE;
quit;
/* Check 4: Analysis dates and study days */
proc print data= ADaM.ADAE(obs=20);
    var USUBJID AESEQ ASEQ TRT01A
        AESTDTC AEENDTC ASTDT AENDT ASTDY AENDY;
run;
/* Check 4: Duplicate analysis sequence */
proc sql;
    select USUBJID, ASEQ, count(*) as N
    from ADaM.ADAE
    group by USUBJID, ASEQ
    having calculated N > 1;
quit;
/* Check 7: AE records without ADSL match */
proc sql;
    select count(*) as Unmatched_AE
    from work.ae_s as a
    left join work.adsl_s as b on a.USUBJID=b.USUBJID
    where missing(b.USUBJID);
quit;