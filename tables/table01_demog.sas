/*===================================================================
 Program      : table01_demographics.sas
 Study        : STUDY01
 Purpose      : Summarize demographic and baseline characteristics
                by treatment group.
 Input        : ADAM.ADSL
 Output       : table01_demographics.pdf
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Calculate descriptive statistics for continuous
                variables, and frequencies and percentages for
                categorical variables.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";  

proc contents data=adam.adsl varnum; run;

/* Step 1 – Calculate age statistics by treatment group */
/* Age summary by treatment group and overall */
proc means data=adam.adsl n mean std median min max maxdec=2;
    class TRT01A;
    var AGE;
    where SAFFL = 'Y';
    output out=age_summary
        n=AGE_N
        mean=AGE_MEAN
        std=AGE_SD
        median=AGE_MEDIAN
        min=AGE_MIN
        max=AGE_MAX;
run;
proc print data=age_summary noobs; run;

/* Step 2. Calculate categorical demographics */
proc freq data=adam.adsl noprint;
    tables TRT01A*SEX /list  out=sex_summary;
    where SAFFL = 'Y';
run;
proc print data=sex_summary noobs; run;

proc freq data=adam.adsl noprint;
    tables TRT01A*RACE /list out=race_summary;
    where SAFFL = 'Y';
run;
proc print data=race_summary noobs; run;

/* 3. Create the final reporting dataset */
*First, create the categorical summary dataset with treatment-specific counts;
/* Combine SEX and RACE frequency datasets */
data cat_counts;
    length Characteristic $12 Category $40;
    set sex_summary(in=s) race_summary(in=r);

    if s then do;
        Characteristic = 'Sex';
        **Category = SEX;
        if sex='F' then Category='Female'; else Category='Male';
    end;
    if r then do;
        Characteristic = 'Race';
        **Category = RACE;
        if race = 'ASIAN' then Category='Asian';
        else if race = 'WHITE' then Category='White';
        else if race = 'OTHER' then Category='Other';
        else Category='Black or African American';
    end;
    keep Characteristic Category TRT01A COUNT;
run;

/* Summarize counts by treatment */
proc sql;
    create table cat_wide as
    select Characteristic, Category,
           sum(case when TRT01A='Drug A' then COUNT else 0 end) as A_N,
           sum(case when TRT01A='Placebo' then COUNT else 0 end) as P_N,
           sum(COUNT) as TOTAL_N
    from cat_counts
    group by Characteristic, Category;
quit;

/* Obtain the population denominators directly from ADSL: */
proc sql noprint;
    select count(*) into :N_A trimmed
    from adam.adsl
    where SAFFL='Y' and TRT01A='Drug A';

    select count(*) into :N_P trimmed
    from adam.adsl
    where SAFFL='Y' and TRT01A='Placebo';

    select count(*) into :N_T trimmed
    from adam.adsl
    where SAFFL='Y';
quit;

/* Format categorical results: */
data cat_report;
    length Characteristic $60 DrugA Placebo Total $30;
    set cat_wide;

    DrugA=cat(strip(put(A_N,3.0)), ' (', strip(put(100*A_N/&N_A,5.1)), '%)');
	Placebo=cat(strip(put(P_N,3.0)), ' (', strip(put(100*P_N/&N_P,5.1)), '%)');
	Total=cat(strip(put(TOTAL_N,3.0)), ' (', strip(put(100*TOTAL_N/&N_T,5.1)), '%)');
	
    Characteristic = catx(': ', Characteristic, Category);
run;

/* 4. Create age reporting rows */
*We can use the existing age_summary dataset;
proc sql noprint;
    select AGE_N, AGE_MEAN, AGE_SD, AGE_MEDIAN, AGE_MIN, AGE_MAX
    into :A_N, :A_MEAN, :A_SD, :A_MED, :A_MIN, :A_MAX trimmed
    from age_summary
    where TRT01A='Drug A';

    select AGE_N, AGE_MEAN, AGE_SD, AGE_MEDIAN, AGE_MIN, AGE_MAX
    into :P_N,:P_MEAN, :P_SD, :P_MED, :P_MIN, :P_MAX trimmed
    from age_summary
    where TRT01A='Placebo';

    select AGE_N, AGE_MEAN, AGE_SD, AGE_MEDIAN, AGE_MIN, AGE_MAX
    into :T_N, :T_MEAN, :T_SD, :T_MED, :T_MIN, :T_MAX trimmed
    from age_summary
    where _TYPE_=0;
quit;

data age_report;
    length Characteristic $60 DrugA Placebo Total $30;

    Characteristic='Age (years) - n';
    DrugA=put(&A_N,3.);
    Placebo=put(&P_N,3.);
    Total=put(&T_N,3.);
    output;
    
    Characteristic='Age (years) - Mean';
    DrugA=put(&A_MEAN,5.1);
    Placebo=put(&P_MEAN,5.1);
    Total=put(&T_MEAN,5.1);
    output;
    
    Characteristic='Age (years) - Standard Deviation';
    DrugA=put(&A_SD,5.1);
    Placebo=put(&P_SD,5.1);
    Total=put(&T_SD,5.1);
    output;
    
    Characteristic='Age (years) - Median';
    DrugA=put(&A_MED,5.1);
    Placebo=put(&P_MED,5.1);
    Total=put(&T_MED,5.1);
    output;

    Characteristic='Age (years) - Minimum, Maximum';
    DrugA=catx(", ", put(&A_MIN,3.), put(&A_MAX,3.));
    Placebo=catx(", ", put(&P_MIN,3.), put(&P_MAX,3.));
    Total=catx(", ", put(&T_MIN,3.), put(&T_MAX,3.));
    output;
run;

/* 5. Combine and generate the final table */
/* Create a reporting dataset with section headers */
data age_section;
    length Characteristic $60 DrugA Placebo Total $30;
    Characteristic = 'Age (years)';
    output;
run;
data race_section;
    length Characteristic $60 DrugA Placebo Total $30;
    Characteristic = 'Race, n (%)';
    output;
run;
data sex_section;
    length Characteristic $60 DrugA Placebo Total $30;
    Characteristic = 'Sex, n (%)';
    output;
run;
data age_detail;
    set age_report;
    Characteristic = strip(tranwrd(Characteristic,'Age (years) - ',''));
run;

data race_detail;
    set cat_report;
    where Characteristic =: 'Race:';
    Characteristic = cats('   ', strip(substr(Characteristic,6)));
run;

data sex_detail;
    set cat_report;
    where Characteristic =: 'Sex:';
    Characteristic = cats('   ', strip(substr(Characteristic,5)));
run;
data demog_report;
    set age_section
        age_detail
        race_section
        race_detail
        sex_section
        sex_detail;
run;

/* Generate the revised Table 1 using PROC REPORT */
options orientation=landscape nodate nonumber topmargin=0.5in
 bottommargin=0.5in leftmargin=0.5in rightmargin=0.5in;
ods listing close;
ods pdf file="&outdir./Table01_Demographic.pdf" style=journal;
proc report data=demog_report nowd headline headskip split='|'
    style(report)=[rules=groups frame=hsides cellpadding=5 cellspacing=0
         font_face="Arial" font_size=9pt]
    style(header)=[font_face="Arial" font_size=9pt font_weight=bold just=center
        borderbottomwidth=1 vjust=middle background=lightgray]
    style(column)=[font_face="Arial" font_size=9pt vjust=middle just=center cellwidth=1.3in];
    columns Characteristic DrugA Placebo Total;
    define Characteristic / display "Demographic Characteristic"
        style(header)=[just=center] style(column)=[just=left cellwidth=2.5in];
    define DrugA / display "Drug A|(N=&N_A)";
    define Placebo / display "Placebo|(N=&N_P)";
    define Total / display "Total|(N=&N_T)";
    compute Characteristic;
        if Characteristic in ('Age (years)', 'Race, n (%)', 'Sex, n (%)')
        then call define(_row_, 'style', 'style=[font_weight=bold background=cxE6EDF7]');
    endcomp;
    compute before;
      line ' ';
   endcomp;
   
    /* footnotes */
    compute after / style=[just=left font_size=8pt font_face="Arial"
        font_weight=medium foreground=black background=white];
        line "  ";
        line "N = Number of subjects in the safety population. n = Number of subjects contributing to the summary.";
        line "Percentages are based on the number of subjects in each treatment group.";
    endcomp;
    
    title1 "Study STUDY01";
    title2 "Table 1. Demographic Characteristics";
    title3 "Safety Population";
run;
title;
ods pdf close;
ods listing;




