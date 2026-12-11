/*===================================================================
 Program    : create_raw_data.sas
 Study      : STUDY01 - Simulated Phase III Diabetes Trial
 Purpose    : Generate synthetic clinical trial raw datasets
 Input      : None (simulated data)
 Output     : RAW.RAW_DM, RAW.RAW_DS, RAW.RAW_EX,
              RAW.RAW_AE, RAW.RAW_LB, RAW.RAW_VS
 Method     : Simulate subject demographics, disposition, exposure,
              adverse events, laboratory results, and vital signs.
 Software   : SAS 9.4
 Note       : All data are synthetic and generated exclusively
              for educational and portfolio demonstration purposes.
 Author     : Jane Wu
 Created    : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/*-----------------------------------------------------*/
/* 1. Generate subject demographics                    */
/*-----------------------------------------------------*/
data subject_base; 
	*Sets the random number seed for reproducible results;
    call streaminit(20261117); 
    do seq = 1 to 100;
        STUDYID = 'STUDY01';
        SUBJID = put(seq, z3.);
        USUBJID = cats(STUDYID, '-', SUBJID);
        SITEID = put(100 + ceil(seq/20), 3.);
        AGE = rand('integer', 35, 75);
        if rand('uniform') < 0.55 then SEX = 'F';
        else SEX = 'M';
        array races[4] $12 _temporary_
            ('WHITE', 'BLACK', 'ASIAN', 'OTHER');
        RACE = races[rand('integer', 1, 4)];
        COUNTRY = 'USA';
        RFICDTC = '2026-01-01';
        BASEDATE = '15JAN2026'd;
        RANDDT = put(BASEDATE, yymmdd10.);
        output;
    end;
    format BASEDATE date9.;
run;

/*-----------------------------------------------------*/
/* 2. Generate balanced random treatment assignment   */
/*-----------------------------------------------------*/
data trt_assign;
    call streaminit(20261118);
    do seq = 1 to 100;
        if seq <= 50 then ARM = 'Drug A';
        else ARM = 'Placebo';
        RANDKEY = rand('uniform');
        output;
    end;
run;

/* Randomly shuffle treatment assignments */
proc sort data=trt_assign; by RANDKEY; run;
/* Reassign sequential subject numbers */
data trt_assign;
    set trt_assign;
    seq = _n_;
    drop RANDKEY;
run;

/*-----------------------------------------------------*/
/* 3. Combine demographics and treatment assignment    */
/*-----------------------------------------------------*/
proc sort data=subject_base; by seq; run;
proc sort data=trt_assign; by seq; run;
data subj_trt;
    merge subject_base trt_assign;
    by seq;
    ACTARM = ARM;
run;

/* Create RAW_DM */
data raw.raw_dm;
    set subj_trt;
    keep STUDYID USUBJID SUBJID SITEID AGE SEX RACE COUNTRY 	
	RFICDTC RANDDT ARM ACTARM;
run;

/*-----------------------------------------------------*/
/* 4. Generate RAW_DS - Subject Disposition            */
/*-----------------------------------------------------*/
data raw.raw_ds;
    set subj_trt;
    call streaminit(20261119);
    DSCAT = 'DISPOSITION EVENT';
    
    if rand('uniform') < 0.08 then do;
        DSDECOD = 'WITHDRAWAL BY SUBJECT';
        DSDT = BASEDATE + 84; * represents Week 12.;
    end;
    else do;
        DSDECOD = 'COMPLETED';
        DSDT = BASEDATE + 168; * 168 represents Week 24;
    end;
    DSTERM = DSDECOD;
    DSSTDTC = put(DSDT, yymmdd10.);
    
    format DSDT date9.;
    keep STUDYID USUBJID DSCAT DSTERM DSDECOD DSSTDTC DSDT;
run;

/*-----------------------------------------------------*/
/* 5. Generate RAW_EX - Drug Exposure                  */
/*-----------------------------------------------------*/
/* Sort source datasets before merging */
proc sort data=subj_trt; by USUBJID; run;
proc sort data=raw.raw_ds out=raw_ds; by USUBJID; run;

/* Merge treatment and disposition information */
data raw.raw_ex;
    merge subj_trt(in=a) raw_ds(keep=USUBJID DSDECOD DSDT);
    by USUBJID;
    if a;
    
    EXTRT = ARM;
    if ARM = 'Drug A' then EXDOSE = 10; else EXDOSE = 0;
    EXDOSU = 'mg';
    EXDOSFRM = 'TABLET';
    EXDOSFRQ = 'QD';
    EXROUTE = 'ORAL';
    EXSTDTC = put(BASEDATE, yymmdd10.);
    EXENDTC = put(DSDT, yymmdd10.);
    
    keep STUDYID USUBJID EXTRT EXDOSE EXDOSU EXDOSFRM EXDOSFRQ 
	EXROUTE EXSTDTC EXENDTC;
run;

/*-----------------------------------------------------*/
/* 6. Prepare subject-level study information          */
/*-----------------------------------------------------*/
data subj_study;
    merge subj_trt(in=a) raw_ds(keep=USUBJID DSDECOD DSDT);
    by USUBJID;
    if a;
run;

/*-----------------------------------------------------*/
/* 7. Generate RAW_LB - Laboratory Results             */
/*-----------------------------------------------------*/
data raw.raw_lb;
    set subj_study;
    call streaminit(20261120);
    length VISIT $10 LBTESTCD $8 LBTEST $30 LBORRES $12 LBORRESU $10 LBDTC $10;
    
    /* Define visit days */
    array visitday[6] _temporary_ (0 28 56 84 126 168);
    array visitname[6] $8 _temporary_
        ('Baseline' 'Week 4' 'Week 8' 'Week 12' 'Week 18' 'Week 24');
    /* Generate baseline laboratory values */
    BASE_HBA1C = 7.5 + rand('uniform') * 2.5;
    BASE_GLUCOSE = 140 + rand('uniform') * 80;

    do i = 1 to 6;
        VISIT = visitname[i];
        VISITNUM = i * 10;
        LABDATE = BASEDATE + visitday[i];
        
        /* Stop collecting data after discontinuation */
        if LABDATE <= DSDT then do;
            LBDTC = put(LABDATE, yymmdd10.);

            /*** HbA1c  ***/
            if i = 1 then HBA1C = BASE_HBA1C;
            else if ARM = 'Drug A' then
                HBA1C = BASE_HBA1C - 1.1 * (i-1)/5 + rand('normal', 0, 0.20);
            else
                HBA1C = BASE_HBA1C - 0.25 * (i-1)/5 + rand('normal', 0, 0.20);
            /* Simulate missing post-baseline values */
            if i > 1 and rand('uniform') < 0.04 then call missing(HBA1C);
            LBTESTCD = 'HBA1C';
            LBTEST = 'Hemoglobin A1c';
            LBORRESU = '%';
            if missing(HBA1C) then LBORRES = '';
            else LBORRES = strip(put(HBA1C, 6.2));
            output;

            /*** Fasting glucose  ***/
            if i = 1 then GLUCOSE = BASE_GLUCOSE;
            else if ARM = 'Drug A' then
                GLUCOSE = BASE_GLUCOSE - 25 * (i-1)/5 + rand('normal', 0, 8);
            else
                GLUCOSE = BASE_GLUCOSE - 5 * (i-1)/5 + rand('normal', 0, 8);
            if i > 1 and rand('uniform') < 0.04 then call missing(GLUCOSE);
            LBTESTCD = 'GLUC';
            LBTEST = 'Fasting Glucose';
            LBORRESU = 'mg/dL';
            if missing(GLUCOSE) then LBORRES = '';
            else LBORRES = strip(put(GLUCOSE, 6.2));
            output;
        end;
    end;
    keep STUDYID USUBJID VISIT VISITNUM LBTESTCD LBTEST LBORRES LBORRESU LBDTC;
run;

/*-----------------------------------------------------*/
/* 8. Generate RAW_VS - Vital Signs                    */
/*-----------------------------------------------------*/
data raw.raw_vs;
    set subj_study;
    if _n_ = 1 then call streaminit(20261121);
    length VISIT $10 VSTESTCD $8 VSTEST $30 VSORRES $12 VSORRESU $10 VSDTC $10;
    array visitday[6] _temporary_ (0 28 56 84 126 168);
    array visitname[6] $8 _temporary_ ('Baseline' 'Week 4' 'Week 8' 
    'Week 12' 'Week 18' 'Week 24');

    /* Generate baseline measurements */
    BASE_WEIGHT = 60 + rand('uniform') * 50;
    BASE_SYSBP = 110 + rand('uniform') * 40;
    BASE_DIABP = 65 + rand('uniform') * 30;

    do i = 1 to 6;
        VISIT = visitname[i];
        VISITNUM = i * 10;
        VSDATE = BASEDATE + visitday[i];
        if VSDATE <= DSDT then do;
            VSDTC = put(VSDATE, yymmdd10.);

            /*** Weight ***/
            if ARM = 'Drug A' then
                WEIGHT = BASE_WEIGHT - 1.5*(i-1)/5 + rand('normal',0,0.5);
            else
                WEIGHT = BASE_WEIGHT - 0.3*(i-1)/5 + rand('normal',0,0.5);
            if i = 1 then WEIGHT = BASE_WEIGHT;
            VSTESTCD = 'WEIGHT';
            VSTEST = 'Body Weight';
            VSORRESU = 'kg';
            VSORRES = strip(put(WEIGHT,6.1));
            output;

            /*** Systolic blood pressure  ***/
            SYSBP = BASE_SYSBP + rand('normal',0,5);
            if i = 1 then SYSBP = BASE_SYSBP;
            VSTESTCD = 'SYSBP';
            VSTEST = 'Systolic Blood Pressure';
            VSORRESU = 'mmHg';
            VSORRES = strip(put(SYSBP,6.0));
            output;

            /*** Diastolic blood pressure  ***/
            DIABP = BASE_DIABP + rand('normal',0,3);
            if i = 1 then DIABP = BASE_DIABP;
            VSTESTCD = 'DIABP';
            VSTEST = 'Diastolic Blood Pressure';
            VSORRESU = 'mmHg';
            VSORRES = strip(put(DIABP,6.0));
            output;
        end;
    end;
    keep STUDYID USUBJID VISIT VISITNUM VSTESTCD VSTEST VSORRES VSORRESU VSDTC;
run;

/*-----------------------------------------------------*/
/* 9. Generate RAW_AE - Adverse Events                 */
/*-----------------------------------------------------*/
data raw.raw_ae;
    set subj_study;
    
    if _n_ = 1 then call streaminit(20261122);
    
    length AETERM AEDECOD $30 AESEV $8 AESER $1 AEOUT $20
           AEACN $20 AESTDTC AEENDTC $10;
    /* Possible adverse events */
    array event_terms[5] $30 _temporary_
        ('HEADACHE' 'NAUSEA' 'DIARRHEA' 'HYPOGLYCEMIA' 'DIZZINESS');

    /* Randomly determine number of adverse events */
    N_AE = rand('integer', 0, 2);
    do AESEQ = 1 to N_AE;
        /* Select adverse event */
        EVENT_INDEX = rand('integer', 1, 5);
        AETERM = event_terms[EVENT_INDEX];
        AEDECOD = AETERM;

        /* Assign severity */
        SEV_INDEX = rand('integer', 1, 3);
        if SEV_INDEX = 1 then AESEV = 'MILD';
        else if SEV_INDEX = 2 then AESEV = 'MODERATE';
        else AESEV = 'SEVERE';
        /* Serious adverse event indicator */
        if rand('uniform') < 0.05 then AESER = 'Y'; else AESER = 'N';

        /* Generate start date */
        AE_START = BASEDATE + rand('integer', 1, 160);
        AESTDTC = put(AE_START, yymmdd10.);
        /* Generate end date */
        if rand('uniform') < 0.10 then do;
            AEENDTC = '';
            AEOUT = 'NOT RECOVERED';
        end;
        else do;
            AE_END = AE_START + rand('integer', 1, 5);
            AEENDTC = put(AE_END, yymmdd10.);
            AEOUT = 'RECOVERED';
        end;

        /* Action taken */
        if rand('uniform') < 0.05 then AEACN = 'DRUG INTERRUPTED';
        else AEACN = 'DOSE NOT CHANGED';
        output;
    end;
    keep STUDYID USUBJID AESEQ AETERM AEDECOD AESEV AESER AESTDTC AEENDTC AEOUT AEACN;
run;

/*-----------------------------------------------------*/
/*  Check structure of all 6 raw datasets             */
/*-----------------------------------------------------*/
proc contents data=raw.raw_dm varnum; run; 
proc contents data=raw.raw_ds varnum; run; 
proc contents data=raw.raw_ex varnum; run; 
proc contents data=raw.raw_ae varnum; run;
proc contents data=raw.raw_lb varnum; run; 
proc contents data=raw.raw_vs varnum; run; 

*Validate treatment assignment;
proc freq data=raw.raw_dm; 
    tables ARM / missing;
run;
*Check disposition;
proc freq data=raw.raw_ds; 
    tables DSDECOD / missing;
run;

*Check laboratory, vital signs, adverse event data;
proc freq data=raw.raw_lb;
    tables LBTEST*VISIT / missing;
run;
proc print data=raw.raw_lb(obs=20); run;
proc freq data=raw.raw_lb;
    tables LBTEST*LBORRESU / missing list;
run;
proc freq data=raw.raw_vs;
    tables VSTESTCD*VISIT / missing;
run;
proc freq data=raw.raw_ae;
    tables AEDECOD AESEV AESER / missing;
run;
**Get a summary of all six datasets;
proc sql;
    title "Clinical Trial Raw Dataset Summary";
    select 'RAW_DM' as Dataset length=12,
           count(*) as Records from raw.raw_dm
    union all
    select 'RAW_DS', count(*) from raw.raw_ds
    union all
    select 'RAW_EX', count(*) from raw.raw_ex
    union all
    select 'RAW_AE', count(*) from raw.raw_ae
    union all
    select 'RAW_LB', count(*) from raw.raw_lb
    union all
    select 'RAW_VS', count(*) from raw.raw_vs;
quit;
title;


