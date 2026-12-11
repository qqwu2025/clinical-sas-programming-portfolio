/*===================================================================
 Program      : table03_teae_soc_pt.sas
 Study        : STUDY01
 Purpose      : Summarize treatment-emergent adverse events
                by System Organ Class and Preferred Term.
 Input        : ADAM.ADSL, ADAM.ADAE
 Output       : table03_teae_soc_pt.pdf
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Calculate distinct subject counts and percentages
                by system organ class, preferred term, and treatment.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas"; 

proc freq data=ADAM.ADAE;
    tables SAFFL*TRT01A/ missing list;
run;

proc sql;
/* Step 1: Safety population denominators */
    create table safety_n as
    select TRT01A,
           count(distinct USUBJID) as Denom
    from ADAM.ADSL
    where SAFFL='Y'
    group by TRT01A
    union all
    select 'Total' as TRT01A,
           count(distinct USUBJID) as Denom
    from ADAM.ADSL
    where SAFFL='Y';

/* Step 2: TEAE subjects by SOC */
    create table teae_soc as
    select TRT01A, AEBODSYS, count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y' and AOCCSFL='Y'
    group by TRT01A, AEBODSYS
    union all
    select 'Total' as TRT01A, AEBODSYS,
           count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y' and AOCCSFL='Y'
    group by AEBODSYS;

/* Step 3: Calculate SOC percentages */
    create table teae_soc_pct as
    select a.TRT01A, a.AEBODSYS, a.n, b.Denom,
           100*a.n/b.Denom as Percent format=6.1
    from teae_soc as a
    left join safety_n as b on a.TRT01A=b.TRT01A
    order by a.AEBODSYS, a.TRT01A;

/* Step 4: TEAE subjects by SOC and PT */
    create table teae_pt as
    select TRT01A, AEBODSYS, AEDECOD,
           count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y' and AOCCFL='Y'
    group by TRT01A, AEBODSYS, AEDECOD
    union all
    select 'Total' as TRT01A, AEBODSYS, AEDECOD,
           count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y' and AOCCFL='Y'
    group by AEBODSYS, AEDECOD;

/* Step 5: Calculate PT percentages */
    create table teae_pt_pct as
    select a.TRT01A, a.AEBODSYS, a.AEDECOD,
           a.n, b.Denom,
           100*a.n/b.Denom as Percent format=6.1
    from teae_pt as a
    left join safety_n as b
        on a.TRT01A=b.TRT01A
    order by a.AEBODSYS, a.AEDECOD, a.TRT01A;


/* Step 6: Overall TEAE subjects */
    create table teae_overall as
    select TRT01A, count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y'
    group by TRT01A
    union all
    select 'Total' as TRT01A, count(distinct USUBJID) as n
    from ADAM.ADAE
    where SAFFL='Y' and TRTEMFL='Y';

/* Calculate overall TEAE percentages */
    create table teae_overall_pct as
    select a.TRT01A, a.n, b.Denom,
           100*a.n/b.Denom as Percent format=6.1
    from teae_overall as a
    left join safety_n as b
        on a.TRT01A=b.TRT01A;
quit;

proc print data=safety_n noobs;
run;
title 'Overall TEAE Subjects';
proc print data=teae_overall_pct noobs;
run;

/* Create dynamic population denominators */
proc sql noprint;
    select Denom into :n_druga trimmed
    from safety_n
    where TRT01A='Drug A';

    select Denom into :n_placebo trimmed
    from safety_n
    where TRT01A='Placebo';

    select Denom into :n_total trimmed
    from safety_n
    where TRT01A='Total';
quit;

/* Validate macro variables */
%put NOTE: Drug A N=&n_druga.;
%put NOTE: Placebo N=&n_placebo.;
%put NOTE: Total N=&n_total.;

/* Call the macro prepare_teae_report()*/
/* Overall TEAE reporting rows */
%prepare_teae_report(indata=teae_overall_pct, outdata=overall_report, rowtype=ALL,
    display='Subjects with at least one TEAE');
    
/* SOC reporting rows */
%prepare_teae_report(indata=teae_soc_pct, outdata=soc_report, rowtype=SOC,
    display=strip(AEBODSYS));
    
/* Preferred-term reporting rows */
%prepare_teae_report(indata=teae_pt_pct, outdata=pt_report, rowtype=PT,
    display=propcase(AEDECOD));

/* Create SOC ordering */
proc sort data=teae_soc_pct(keep=AEBODSYS) out=soc_order_t nodupkey;
    by AEBODSYS;
run;
data soc_order;
    set soc_order_t;
    SocOrd = _N_;
run;
/* Create preferred-term ordering */
proc sort data=teae_pt_pct (keep=AEBODSYS AEDECOD) out=pt_order nodupkey;
    by AEBODSYS AEDECOD;
run;
data pt_order;
    merge pt_order(in=a) soc_order(keep=AEBODSYS SocOrd);
    by AEBODSYS;
    if a;

    if first.AEBODSYS then PTSeq=0;
    PTSeq+1;
run;

/* For preferred terms, retain the ordering variables from your previous steps. */
proc sql;
    create table soc_final as
    select a.*, b.SocOrd
    from soc_report as a
    left join soc_order as b on a.AEBODSYS=b.AEBODSYS;

    create table pt_final as
    select a.*, b.SocOrd,  b.PTSeq as RowSeq
    from pt_report as a
    left join work.pt_order as b on a.AEBODSYS=b.AEBODSYS and a.AEDECOD=b.AEDECOD;
quit;
/* Assign the SOC row sequence: */
data soc_final2;
    set soc_final;
    RowOrd=SocOrd;
    RowSeq=0;
run;
data work.pt_final2;
    set work.pt_final;
    RowOrd=SocOrd;
run;

/* 4. Combine all three reporting levels */
data teae_long;
    set overall_report soc_final2 pt_final2;
run;
/* Sort the records: */
proc sort data=teae_long;
    by RowOrd RowSeq RowType TrtVar;
run;
/* Transpose the treatment groups into columns: */
proc transpose data=teae_long out=teae_wide(drop=_NAME_);
    by RowOrd RowSeq RowType Display;
    id TrtVar;
    var Result;
run;

/* Generate the final publication-style table */
options orientation=landscape nodate nonumber topmargin=0.5in
 bottommargin=0.5in leftmargin=0.5in rightmargin=0.5in;
ods listing close;
ods pdf file="&outdir./Table03_teae_soc_pt.pdf" style=journal; 
title1 "Study STUDY01";
title2 "Table 3. Summary of Treatment-Emergent Adverse Events";
title3 "By System Organ Class and Preferred Term";
title4 "Safety Population";
proc report data=teae_wide nowd headline headskip missing split='|'
    style(report)=[cellpadding=4 cellspacing=0
        frame=hsides rules=groups]
    style(header)=[font_weight=bold font_size=10pt
        foreground=black background=lightgray]
    style(column)=[font_size=10pt foreground=black cellwidth=1.4in just=center];

    columns RowOrd RowSeq RowType Display Drug_A Placebo Total;
    define RowOrd / order noprint;
    define RowSeq / order noprint;
    define RowType / order noprint;
    define Display / display "System Organ Class /|Preferred Term"
        style(column)=[cellwidth=4.0in just=left]
        style(header)=[just=left];
    define Drug_A / display "Drug A|(N=&n_druga.)";
    define Placebo / display "Placebo|(N=&n_placebo.)";
    define Total / display "Total|(N=&n_total.)";

    /* Format overall, SOC and PT rows */
    compute Display;
        if RowType in ('ALL', 'SOC') then
            call define(_ROW_, 'STYLE','STYLE=[FONT_WEIGHT=BOLD]');
        else if RowType = 'PT' then
            call define(_COL_, 'STYLE', 'STYLE=[LEFTMARGIN=0.15in]');
    endcomp;
    
    /* Footnotes */
    compute after / style=[just=left font_size=8pt font_face="Arial"
        font_weight=medium foreground=black background=white];
        line " ";
        line "TEAE = Treatment-Emergent Adverse Event.";
        line "Percentages are based on the number of subjects in the corresponding safety population.";
    endcomp;
run;
title;
ods pdf close;
ods listing;


/* Check 1: Overall TEAE subjects versus ADSL */
proc sql;
    select a.TRT01A,
           a.n as TEAE_Subjects,
           b.N as Safety_Subjects,
           100*a.n/b.N as Percent format=6.1
    from work.teae_overall_pct as a
    left join work.safety_n as b on a.TRT01A=b.TRT01A;
quit;
/* Check 2: Overall TEAE subjects versus SOC counts */ 
*Verify that the overall count is at least as large as every SOC count within each treatment group.;
proc sql;
    select a.TRT01A,
           a.n as TEAE_Subjects,
           b.N as teae_soc
    from work.teae_overall_pct as a
    left join work.teae_soc as b on a.TRT01A=b.TRT01A;
quit;
/* Check 3: Subject counts versus preferred-term counts */
*Confirm that each preferred-term count does not exceed its corresponding SOC count;
proc sql;
    select a.TRT01A, a.AEBODSYS, a.AEDECOD,
           a.n as teae_pt,
           b.N as teae_soc
    from work.teae_pt as a
    right join work.teae_soc as b on a.TRT01A=b.TRT01A and a.AEBODSYS=b.AEBODSYS
    order by a.TRT01A, a.AEBODSYS, a.AEDECOD;
quit;







