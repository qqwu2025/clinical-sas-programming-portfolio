/*===================================================================
 Program      : figure03_teae_by_pt.sas
 Study        : STUDY01
 Purpose      : Plot the incidence of treatment-emergent adverse
                events by preferred term and treatment group.
 Input        : ADAM.ADSL, ADAM.ADAE
 Output       : figure03_teae_by_pt.png
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Calculate distinct subject counts and percentages
                by preferred term and treatment; generate a bar chart.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1: Safety population denominators */
proc sql;
    create table work.fig3_denom as
    select TRT01A, count(distinct USUBJID) as BigN
    from adam.adsl
    where SAFFL = 'Y' and TRT01A in ('Drug A', 'Placebo')
    group by TRT01A
    order by TRT01A;
quit;
proc print data=work.fig3_denom noobs;
run;

/* Step 2: Select safety population TEAEs */
proc sql;
    create table fig3_ae as
    select a.USUBJID, b.TRT01A, a.AEDECOD, a.AEBODSYS, a.TRTEMFL
    from adam.adae as a
    inner join adam.adsl as b on a.USUBJID = b.USUBJID
    where a.SAFFL = 'Y' and b.SAFFL = 'Y' and a.TRTEMFL = 'Y'
          and b.TRT01A in ('Drug A', 'Placebo');
quit;
/* Validate input data */
proc sql;
    select count(*) as Total_TEAE_Records,
           count(distinct USUBJID) as Total_TEAE_Subjects,
           count(distinct AEDECOD) as Unique_PT,
           sum(missing(AEDECOD)) as Missing_PT
    from fig3_ae;
quit;
proc freq data=fig3_ae;
    tables AEDECOD / missing;
run;

/* Step 3: Deduplicate by subject and preferred term */
proc sort data=fig3_ae out=fig3_unique
              (keep=USUBJID TRT01A AEDECOD) nodupkey;
    by TRT01A AEDECOD USUBJID;
run;
/* Validate deduplicated dataset */
proc sql;
    select count(*) as Total_Subject_PT,
           count(distinct USUBJID) as Unique_Subjects,
           count(distinct AEDECOD) as Unique_PT
    from fig3_unique;
quit;

/* Step 4: Calculate preferred term subject counts */
proc sql;
    create table fig3_num as
    select TRT01A, AEDECOD, count(distinct USUBJID) as EventN
    from fig3_unique
    group by TRT01A, AEDECOD
    order by AEDECOD, TRT01A;
quit;
proc print data=fig3_num noobs;
run;

/* Step 5A. Calculate pooled safety population denominator */
proc sql;
    create table fig3_total_denom as
    select count(distinct USUBJID) as TotalN
    from adam.adsl
    where SAFFL = 'Y' and TRT01A in ('Drug A', 'Placebo');
quit;
/* Step 5B. Calculate pooled preferred term counts */
proc sql;
    create table fig3_pooled as
    select AEDECOD, count(distinct USUBJID) as PooledN
    from fig3_unique
    group by AEDECOD;
quit;
/* Step 5C. Calculate pooled percentages */
proc sql;
    create table fig3_rank_input as
    select a.AEDECOD, a.PooledN, b.TotalN,
           case when b.TotalN > 0 then 100*a.PooledN/b.TotalN
               else .
           end as PooledPct format=5.1
    from fig3_pooled as a
    cross join fig3_total_denom as b
    order by PooledPct desc, AEDECOD;
quit;
/* Step 5D. Assign preferred term display order */
data fig3_rank;
    length PT_Label $100;
    set fig3_rank_input;
    PT_Order = _N_;
    PT_Label = propcase(AEDECOD);
    label PT_Order  = "Preferred Term Display Order"
          PooledN   = "Pooled Subject Count"
          PooledPct = "Pooled Incidence (%)";
run;
proc print data=fig3_rank noobs;
run;
/* Step 6A: Create complete treatment-PT shell */
proc sql;
    create table fig3_shell as
    select a.TRT01A, a.BigN, b.AEDECOD, b.PT_Label,
           b.PT_Order, b.PooledN, b.PooledPct
    from work.fig3_denom as a
    cross join work.fig3_rank as b
    order by b.PT_Order, a.TRT01A;
quit;
/* Step 6B. Merge actual counts into the template */
proc sql;
    create table fig3_summary as
    select a.*, coalesce(b.EventN, 0) as EventN
    from fig3_shell as a
    left join fig3_num as b 
    on a.TRT01A = b.TRT01A and a.AEDECOD = b.AEDECOD
    order by a.PT_Order, a.TRT01A;
quit;
/* Step 7: Create figure-ready dataset */
data fig3_teae;
    length TRT_Label $50 Bar_Label $30;
    set fig3_summary;
    
    /* Calculate treatment-specific incidence */
    if BigN > 0 then  Pct = 100 * EventN / BigN;
    else Pct = .;
    
    /* Dynamic treatment legend */
    TRT_Label = catx(' ', TRT01A, cats('(N=', put(BigN, 8.), ')'));
    
    /* Dynamic bar label */
    Bar_Label = catx(' ', put(EventN, 8.), cats('(', put(Pct, 5.1), '%)'));
    label AEDECOD   = "Preferred Term"
          PT_Label  = "Preferred Term"
          TRT01A    = "Actual Treatment"
          BigN      = "Safety Population"
          EventN    = "Number of Subjects"
          Pct       = "Percentage of Subjects"
          TRT_Label = "Treatment Group"
          Bar_Label = "Number and Percentage";
    format Pct PooledPct 5.1;
run;
proc sort data=fig3_teae;
    by PT_Order TRT01A;
run;
proc print data=fig3_teae noobs;
    var PT_Order PT_Label TRT01A BigN EventN Pct PooledN 
	PooledPct TRT_Label Bar_Label;
run;

/* Step 8: Derive dynamic X-axis maximum */
proc sql noprint;
    select max(Pct) into :fig3_maxpct trimmed
    from fig3_teae;
quit;
data _null_;
    MaxPct = &fig3_maxpct;
    /* Add space for bar labels */
    XMax = min(100, max(20, ceil((MaxPct + 10)/10)*10) );
    call symputx('fig3_xmax', XMax, 'G');
run;
%put NOTE: FIG3_MAXPCT = &fig3_maxpct;
%put NOTE: FIG3_XMAX   = &fig3_xmax;

/* Step 10: Generate Figure 7 */
ods listing gpath="&root./output" image_dpi=300;;
ods graphics / reset width=9in height=5.5in
    imagename="figure03_teae_by_pt" imagefmt=png;
    
title1 "Figure 3. TEAEs by Preferred Term and Treatment Group";
title2 "Safety Population";
footnote1 j=l h=8pt "TEAE = Treatment-Emergent Adverse Event";
footnote2 j=l h=8pt "Each subject is counted once within each preferred term";
footnote3 j=l h=8pt "Percentages are based on the number of subjects in each safety treatment group";
*footnote4 j=l h=8pt "Preferred terms are ordered by decreasing pooled incidence.";
proc sgplot data=fig3_teae;
    styleattrs datacolors=(CX4472C4 CXED7D31);
    
    hbarparm category=PT_Label response=Pct / group=TRT_Label
        groupdisplay=cluster grouporder=ascending
        barwidth=0.8 datalabel=Bar_Label
        datalabelattrs=(size=10 weight=bold)
        outlineattrs=(color=black);
        
    yaxis label="Preferred Term" discreteorder=data;
    xaxis label="Percentage of Subjects (%)"
          values=(0 to &fig3_xmax by 10) offsetmax=0.12
          grid gridattrs=(color=lightgray);
          
    keylegend / title="" location=outside position=top across=2;
run;
title;
footnote;
ods pdf close;
