/*===================================================================
 Program      : listing01_teae.sas
 Study        : STUDY01
 Purpose      : List treatment-emergent adverse events by subject.
 Input        : ADAM.ADAE
 Output       : listing01_teae.pdf
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Select treatment-emergent adverse events and
                generate a subject-level listing using PROC REPORT.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1. Create the TEAE listing dataset */
data adae_listing1;
    set adam.adae;
    where SAFFL='Y' and TRTEMFL='Y';
    format ASTDT AENDT DATE9.;
run;
/* Sort by treatment and subject */
proc sort data=adae_listing1;
    by TRT01A USUBJID AEBODSYS AEDECOD ASTDT AESEQ;
run;
/* Step 2. Validate the TEAE listing */
proc sql;
    select TRT01A,
           count(*) as Total_TEAEs,
           count(distinct USUBJID) as Total_Subjects
    from adae_listing1
    group by TRT01A;
quit;
proc freq data=adae_listing1;
    tables TRTEMFL AESER AESEV / missing;
run;
/* Step 3. Generate Listing 1 */
options orientation=landscape papersize=A4 nodate nonumber topmargin=0.5in
        bottommargin=0.5in leftmargin=0.4in rightmargin=0.4in;
ods escapechar='^';
ods pdf file="&outdir./listing01_teae.pdf" style=journal;
title1 j=c font="Arial" height=10pt "Study STUDY01";
title2 j=c font="Arial" height=10pt "Listing 1. Treatment-Emergent Adverse Events";
title3 j=c font="Arial" height=10pt "Safety Population";
footnote1 j=l font="Arial" height=8pt
    "Note: Only treatment-emergent adverse events are included.";
footnote2 j=l font="Arial" height=8pt
    "A missing end date indicates that the end date is unavailable.";
footnote3 j=l font="Arial" height=8pt
    "Source: ADAE" j=r "Page ^{thispage} of ^{lastpage}";
proc report data=adae_listing1 nowd split='|'
    style(report)=[frame=hsides rules=groups cellpadding=3pt cellspacing=0
        background=white bordercolor=black borderwidth=0.5pt outputwidth=100%]
    style(header)=[font_face="Arial" font_size=8pt font_weight=bold
        foreground=black background=white just=center]
    style(column)=[font_face="Arial" font_size=8pt foreground=black
        background=white vjust=top];

    columns TRT01A USUBJID AEBODSYS AEDECOD AETERM ASTDT AENDT
            ASTDY AENDY AESEV AESER AEACN AEOUT;
    define TRT01A / order left "Treatment" style(column)=[cellwidth=0.60in];
    define USUBJID / display center "Subject ID" style(column)=[cellwidth=0.85in];
    define AEBODSYS / display left "System Organ Class" style(column)=[cellwidth=1.20in];
    define AEDECOD / display left "Preferred Term" style(column)=[cellwidth=0.90in];
    define AETERM / display left "Reported Term" style(column)=[cellwidth=0.90in];
    define ASTDT / display center "Start Date" format=date9. style(column)=[cellwidth=0.75in];
    define AENDT / display center "End Date" format=date9. style(column)=[cellwidth=0.75in];
    define ASTDY / display center "Start|Day" style(column)=[cellwidth=0.40in];
    define AENDY / display center "End|Day" style(column)=[cellwidth=0.40in];
    define AESEV / display center "Severity" style(column)=[cellwidth=0.65in];
    define AESER / display center "Serious" style(column)=[cellwidth=0.45in];
    define AEACN / display left "Action Taken" style(column)=[cellwidth=1.00in];
    define AEOUT / display left "Outcome" style(column)=[cellwidth=1.30in];
run;
ods pdf close;
title;
footnote;