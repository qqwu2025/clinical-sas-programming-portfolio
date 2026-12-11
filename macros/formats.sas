/*===================================================================
 Program      : formats.sas
 Study        : STUDY01
 Purpose      : Define reusable SAS formats for standardized
                data presentation and clinical reporting
 Input        : None
 Output       : User-defined SAS formats (FORMATS)
 Reference    : Project Formatting Conventions
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-07
====================================================================*/

proc format;

    /* Sex */
    value $sexfmt
        'M' = 'Male'
        'F' = 'Female';

    /* Race */
	value $racefmt
    	'WHITE'                     = 'White'
    	'BLACK OR AFRICAN AMERICAN' = 'Black or African American'
    	'OTHER'                     = 'Other'
    	'ASIAN'                     = 'Asian';

    /* Treatment arm */
    value $armfmt
        'DRUGA'   = 'Drug A'
        'PLACEBO' = 'Placebo';

    /* Analysis visit */
    value visitfmt
        10 = 'Baseline'
        20 = 'Week 4'
        30 = 'Week 8'
        40 = 'Week 12'
        50 = 'Week 18'
        60 = 'Week 24';

run;
/*===================================================================
 Program      : formats.sas
 Study        : STUDY01
 Purpose      : Define custom SAS formats used throughout the project
 				for AVISITN and other commonly displayed values
 Input        : 
 Output       : User-defined SAS formats available for all programs
 Reference    : Project Formatting Standards
 Author     : Jane Wu
 Created    : 2026-12-07
====================================================================*/
proc format;
	/* Sex: values in the real data are 'M' and 'F' */
	value $sexfmt 
		'M'='Male' 
		'F'='Female';

	/* Race: values are full uppercase strings in this dataset */
	value $racefmt 
		'WHITE'='White' 
		'BLACK OR AFRICAN AMERICAN'='Black or African American' 
		'OTHER'='Other' 
		'ASIAN'='Asian';

	/* Treatment arm codes from ARMCD in DM */
	value $armfmt 
		'DRUGA'='Drug A'  
		'PLACEBO'='Placebo';

	/* AVISITN numeric values from ADVS */
    value visitfmt
        10 = 'Baseline'
        20 = 'Week 4'
        30 = 'Week 8'
        40 = 'Week 12'
        50 = 'Week 18'
        60 = 'Week 24';
run;