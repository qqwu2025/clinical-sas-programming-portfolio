/*===================================================================
 Program      : table02_baseline_disease.sas
 Study        : STUDY01
 Purpose      : Summarize baseline disease characteristics
                by treatment group.
 Input        : ADAM.ADSL, ADAM.ADLB
 Output       : table02_baseline_disease.pdf
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Intent-to-Treat Population
 Method       : Calculate descriptive statistics for baseline
                HbA1c and fasting glucose.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas"; 

/* Step 1 – Merge ITT population flag from ADSL into ADLB */
proc sql;
    create table adlb_itt as
    select a.*, b.ITTFL
    from adam.adlb as a
    left join adam.adsl as b
        on a.USUBJID = b.USUBJID;
quit;
/* Check ITT population */
proc freq data=adlb_itt;
    tables ITTFL / missing;
run;
/* Select baseline records for ITT subjects */
data baseline_disease;
    set adlb_itt;
    where ABLFL='Y' and ITTFL='Y';
run;

/* Step 2 – Validate baseline records */
*confirm that each subject has exactly one baseline record for each parameter;
/* Check parameter distribution */
proc freq data=baseline_disease;
    tables PARAMCD / missing;
run;
/* Check duplicate baseline records */
proc sort data=baseline_disease out=baseline_sorted;
    by USUBJID PARAMCD;
run;
proc sort data=baseline_sorted nodupkey dupout=baseline_duplicates;
    by USUBJID PARAMCD;
run;
proc sql;
    select count(*) as Duplicate_Count
    from baseline_duplicates;
quit;

/* Check missing baseline values */
proc means data=baseline_disease n nmiss;
    class PARAMCD;
    var AVAL;
run;

/* Step 3 – Calculate descriptive statistics by treatment */
* calculate the statistics for Drug A, Placebo, and Total;
proc means data=baseline_disease n mean std median min max maxdec=2;
    class PARAMCD TRT01A;
    var AVAL;
    output out=baseline_summary
        n=N mean=MEAN std=SD median=MEDIAN min=MIN max=MAX;
run;
/* Keep treatment-specific and overall results */
*_TYPE_=2: Overall statistics for each parameter.
 _TYPE_=3: Treatment-specific statistics for each parameter.;
data baseline_summary_final;
    set baseline_summary;
    where _TYPE_ in (2,3);
run;
proc print data=baseline_summary_final noobs;run;

/*** Create the final reporting dataset ***/
/* Step 1: Reshape baseline statistics */
proc sql;
    create table baseline_wide as
    select PARAMCD,
        /* Drug A */
        max(case when _TYPE_=3 and TRT01A='Drug A' then N end) as A_N,
        max(case when _TYPE_=3 and TRT01A='Drug A' then MEAN end) as A_MEAN,
        max(case when _TYPE_=3 and TRT01A='Drug A' then SD end) as A_SD,
        max(case when _TYPE_=3 and TRT01A='Drug A' then MEDIAN end) as A_MEDIAN,
        max(case when _TYPE_=3 and TRT01A='Drug A' then MIN end) as A_MIN,
        max(case when _TYPE_=3 and TRT01A='Drug A' then MAX end) as A_MAX,

        /* Placebo */
        max(case when _TYPE_=3 and TRT01A='Placebo' then N end) as P_N,
        max(case when _TYPE_=3 and TRT01A='Placebo' then MEAN end) as P_MEAN,
        max(case when _TYPE_=3 and TRT01A='Placebo' then SD end) as P_SD,
        max(case when _TYPE_=3 and TRT01A='Placebo' then MEDIAN end) as P_MEDIAN,
        max(case when _TYPE_=3 and TRT01A='Placebo' then MIN end) as P_MIN,
        max(case when _TYPE_=3 and TRT01A='Placebo' then MAX end) as P_MAX,
        /* Total */
        max(case when _TYPE_=2 then N end) as T_N,
        max(case when _TYPE_=2 then MEAN end) as T_MEAN,
        max(case when _TYPE_=2 then SD end) as T_SD,
        max(case when _TYPE_=2 then MEDIAN end) as T_MEDIAN,
        max(case when _TYPE_=2 then MIN end) as T_MIN,
        max(case when _TYPE_=2 then MAX end) as T_MAX
    from baseline_summary_final
    group by PARAMCD;
quit;

/* Step 2: Create reporting rows */
data table2_report;
    length Characteristic $60 DrugA Placebo Total $30;
    set baseline_wide;

    /* Hemoglobin A1c */
    if PARAMCD='HBA1C' then do;
        Characteristic='Hemoglobin A1c (%)';
        DrugA='';
        Placebo='';
        Total='';
        output;

        Characteristic='   n';
        DrugA=put(A_N,3.);
        Placebo=put(P_N,3.);
        Total=put(T_N,3.);
        output;

		Characteristic='   Mean';
        DrugA=put(A_MEAN,5.2);
        Placebo=put(P_MEAN,5.2);
        Total=put(T_MEAN,5.2);
        output;
        
		Characteristic='   Standard Deviation';
        DrugA=put(A_SD,5.2);
        Placebo=put(P_SD,5.2);
        Total=put(T_SD,5.2);
        output;

        Characteristic='   Median';
        DrugA=put(A_MEDIAN,5.2);
        Placebo=put(P_MEDIAN,5.2);
        Total=put(T_MEDIAN,5.2);
        output;

        Characteristic='   Minimum, Maximum';
        DrugA=catx(", ", put(A_MIN,5.2), put(A_MAX,5.2));
        Placebo=catx(", ", put(P_MIN,5.2), put(P_MAX,5.2));
        Total=catx(", ", put(T_MIN,5.2), put(T_MAX,5.2));
        output;
    end;

    /* Fasting Glucose */
    else if PARAMCD='GLUC' then do;
        Characteristic='Fasting Glucose (mg/dL)';
        DrugA='';
        Placebo='';
        Total='';
        output;

        Characteristic='   n';
        DrugA=put(A_N,3.);
        Placebo=put(P_N,3.);
        Total=put(T_N,3.);
        output;
        
		Characteristic='   Mean';
        DrugA=put(A_MEAN,6.1);
        Placebo=put(P_MEAN,6.1);
        Total=put(T_MEAN,6.1);
        output;
        
		Characteristic='   Standard Deviation';
        DrugA=put(A_SD,6.1);
        Placebo=put(P_SD,6.1);
        Total=put(T_SD,6.1);
        output;

        Characteristic='   Median';
        DrugA=put(A_MEDIAN,6.2);
        Placebo=put(P_MEDIAN,6.2);
        Total=put(T_MEDIAN,6.2);
        output;

        Characteristic='   Minimum, Maximum';
		DrugA=catx(", ", put(A_MIN,6.2), put(A_MAX,6.2));
        Placebo=catx(", ", put(P_MIN,6.2), put(P_MAX,6.2));
        Total=catx(", ", put(T_MIN,6.2), put(T_MAX,6.2));
        output;
    end;
    keep Characteristic DrugA Placebo Total;
run;

/***  Generate final Table 2 using PROC REPORT ***/
options orientation=landscape nodate nonumber topmargin=0.5in
 bottommargin=0.5in leftmargin=0.5in rightmargin=0.5in;
ods listing close;
ods pdf file="&outdir./Table02_Baseline_Disease.pdf" style=journal;  
proc report data=table2_report nowd headline headskip split='|'
	style(report)=[rules=groups frame=hsides cellpadding=5 cellspacing=0
         font_face="Arial" font_size=9pt]
    style(header)=[font_face="Arial" font_size=9pt font_weight=bold just=center
        borderbottomwidth=1 vjust=middle background=lightgray]
    style(column)=[font_face="Arial" font_size=9pt vjust=middle just=center cellwidth=1.3in];

    columns Characteristic DrugA Placebo Total;
    define Characteristic / display "Disease Characteristic"
        style(column)=[just=left cellwidth=3.2in];
    define DrugA / display "Drug A|(N=50)";
    define Placebo / display "Placebo|(N=50)";
    define Total / display "Total|(N=100)";

    compute Characteristic;
        if Characteristic in ('Hemoglobin A1c (%)', 'Fasting Glucose (mg/dL)')
        then call define(_row_, 'style', 'style=[font_weight=bold background=cxE6EDF7]');
    endcomp;
    
    compute before;
      line ' ';
    endcomp;
    
    compute after / style=[just=left font_size=8pt font_face="Arial"
        font_weight=medium foreground=black background=white];
        line " ";
        line "N = Number of subjects in the intent-to-treat (ITT) population.";
        line "n = Number of subjects with non-missing baseline measurements.";
    endcomp;
    
    title1 "Study STUDY01";
    title2 "Table 2. Baseline Disease Characteristics";
    title3 "Intent-to-Treat Population";
run;
title;
ods pdf close;
ods listing;


