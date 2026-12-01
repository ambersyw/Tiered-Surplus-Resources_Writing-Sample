* A: Extract targeted participants and variables needed from person file
use "/Users/amberwong/Downloads/ecfps2020person_202306.dta", clear
keep if age >= 10 & age <= 15
keep pid fid20 pid_a_f pid_a_m age gender cid20 urban20 qk7m qk701m qq701a qn2 qn201_b_2 qn3 pt1 pt2 pt201 pt3 pt301 pt4 pt401 pt5 pt501 pt8 qk6
tempfile target_children
save `target_children'

* B: Merge with famconf.dta for sibship info by matching fid20
* Step 1: find out pid_f, pid_m and their respective edu level
keep fid20
duplicates drop
tempfile target_fids
save `target_fids'

use "/Users/amberwong/Downloads/ecfps2020famconf_202306.dta"
merge m:1 fid20 using `target_fids', keep(match) nogen
merge m:1 pid using `target_children', keep(match master)
keep pid fid20 pid_a_f tb4_a20_f pid_a_m tb4_a20_m age gender cid20 urban20 qk7m qk701m qq701a qn2 qn201_b qn3 pt1 pt2 pt201 pt3 pt301 pt4 pt401 pt5 pt501 pt8 qk6
gen is_target_child = (age >= 10 & age <= 15 & !missing(age))
keep if is_target_child == 1
drop is_target_child
rename tb4_a20_f father_highest_edu
rename tb4_a20_m mother_highest_edu
rename pid_a_m pid_m
rename pid_a_f pid_f
tempfile target_child_info
save `target_child_info'

* Step 2: Extract sibship info from mom
keep pid_m
duplicates drop
rename pid_m pid
tempfile pid_m
save `pid_m'

use "/Users/amberwong/Downloads/ecfps2020famconf_202306.dta"
keep pid pid_a_c1 tb2_a_c1 tb1y_a_c1 pid_a_c2 tb2_a_c2 tb1y_a_c2 pid_a_c3 tb2_a_c3 tb1y_a_c3 pid_a_c4 tb2_a_c4 tb1y_a_c4 pid_a_c5 tb2_a_c5 tb1y_a_c5 pid_a_c6 tb2_a_c6 tb1y_a_c6 pid_a_c7 tb2_a_c7 tb1y_a_c7 pid_a_c8 tb2_a_c8 tb1y_a_c8 pid_a_c9 tb2_a_c9 tb1y_a_c9 pid_a_c10 tb2_a_c10 tb1y_a_c10
merge m:1 pid using `pid_m', keep(match) nogen
rename pid pid_m
mvdecode _all, mv(-8)
egen total_m_children = rownonmiss(pid_a_c1-pid_a_c10)
generate sibship_size = ((total_m_children/3) - 1)
replace sibship_size = ceil(sibship_size)
drop total_m_children
tempfile mom_sibship
save `mom_sibship'

* Step 3: Match with `target_child_info'
use `target_child_info'
merge m:1 pid_m using `mom_sibship', keep(match) nogen
save "/Users/amberwong/Downloads/child_UoA_wide_2020.dta", replace

* Step 4: Calculate birth order, sibling info in long form
use "/Users/amberwong/Downloads/child_UoA_wide_2020.dta", clear
preserve
keep pid age pid_a_c1 tb2_a_c1 tb1y_a_c1 pid_a_c2 tb2_a_c2 tb1y_a_c2 pid_a_c3 tb2_a_c3 tb1y_a_c3 pid_a_c4 tb2_a_c4 tb1y_a_c4 pid_a_c5 tb2_a_c5 tb1y_a_c5 pid_a_c6 tb2_a_c6 tb1y_a_c6 pid_a_c7 tb2_a_c7 tb1y_a_c7 pid_a_c8 tb2_a_c8 tb1y_a_c8 pid_a_c9 tb2_a_c9 tb1y_a_c9 pid_a_c10 tb2_a_c10 tb1y_a_c10 sibship_size
forval i = 1/10 {
  rename pid_a_c`i'     sib_pid`i'
  rename tb2_a_c`i'   sib_gender`i'
  rename tb1y_a_c`i'  sib_birthyear`i'
}
reshape long sib_pid sib_gender sib_birthyear, i(pid) j(sibling_slot)
drop if missing(sib_pid) & missing(sib_birthyear)

* 4.1 Birth order
generate child_year = 2020 - age
replace sib_birthyear = . if sib_birthyear < 0
bysort pid (sib_birthyear): gen rank_in_family = _n if !missing(sib_birthyear)
format pid %15.0g
bysort pid: egen total_sibs_in_array = count(sib_birthyear)
gen is_target_child = (child_year == sib_birthyear)
gen birth_order = ""
replace birth_order = "oldest" if rank_in_family == 1
replace birth_order = "youngest" if rank_in_family == total_sibs_in_array & total_sibs_in_array > 1
replace birth_order = "middle" if rank_in_family > 1 & rank_in_family < total_sibs_in_array & total_sibs_in_array > 2
gen birth_order_num = .
replace birth_order_num = 1 if birth_order == "oldest"
replace birth_order_num = 2 if birth_order == "middle"
replace birth_order_num = 3 if birth_order == "youngest"
label define lb_bo 1 "Oldest" 2 "Middle" 3 "Youngest"
label values birth_order_num lb_bo

* 4.2 Sibling gender
gen is_male_sib = 0
replace is_male_sib = 1 if sib_gender == 1
gen is_female_sib = 0
replace is_female_sib = 1 if sib_gender == 0
gen is_actual_sibling = (sib_birthyear != child_year)
bysort pid: egen n_brothers = total(is_male_sib * is_actual_sibling)
bysort pid: egen n_sisters  = total(is_female_sib * is_actual_sibling)
label variable n_brothers "Number of Brothers"
label variable n_sisters  "Number of Sisters"

* 4.3 Age spacing
gen sib_age_diff = abs(child_year - sib_birthyear) if is_actual_sibling == 1
bysort pid: egen avg_age_spacing = mean(sib_age_diff)
label variable avg_age_spacing "Average Sibling Age Difference (Years)"
drop sibling_slot
keep if is_target_child == 1
duplicates drop pid, force
keep pid age sibship_size birth_order_num n_brothers n_sisters avg_age_spacing
tempfile child_sibship
save `child_sibship'
restore


* C: Merge sibship data back with the child data wide file
use "/Users/amberwong/Downloads/child_UoA_wide_2020.dta"
merge m:1 pid using `child_sibship', keep(match) nogen
format pid pid_f pid_m %15.0g
drop pid_a_c1 tb2_a_c1 tb1y_a_c1 pid_a_c2 tb2_a_c2 tb1y_a_c2 pid_a_c3 tb2_a_c3 tb1y_a_c3 pid_a_c4 tb2_a_c4 tb1y_a_c4 pid_a_c5 tb2_a_c5 tb1y_a_c5 pid_a_c6 tb2_a_c6 tb1y_a_c6 pid_a_c7 tb2_a_c7 tb1y_a_c7 pid_a_c8 tb2_a_c8 tb1y_a_c8 pid_a_c9 tb2_a_c9 tb1y_a_c9 pid_a_c10 tb2_a_c10 tb1y_a_c10
save "/Users/amberwong/Downloads/To-Do on Flights/2010 & 2020/CFPS2020/child_UoA_wide_2020.dta", replace
tempfile v1
save `v1'

* D: Merge with variables in ecfps2020child_202306.dta
keep pid
tempfile child_pid_merge
save `child_pid_merge'

use "/Users/amberwong/Downloads/ecfps2020child_202306.dta"
keep pid wc1 wd501a wd502a wd503a wd504a wd501b wb202 wb203 wc3n wd4 wd402 wt1 wt2 wt3 wt4 wt5 wt6 wt7 wt8 wt201 wt301 wt401 wt501 wt601 wt701 wd2 wd501b wf4_s_1 wf4_s_2 wf4_s_3 wf4_s_4 wf4_s_5 wf401_s_1hour wf401_s_2hour wf401_s_3hour wf401_s_4hour wf401_s_5hour
merge m:1 pid using `child_pid_merge', keep(match) nogen
tempfile child_proxy
save `child_proxy'

merge m:1 pid using `v1', keep(match) nogen
save "/Users/amberwong/Downloads/v2_2020.dta", replace
tempfile v2
save `v2'

* E: Merge with family income from famecon.dta
keep fid20
tempfile fid20_temp
save `fid20_temp'

use "/Users/amberwong/Downloads/ecfps2020famecon_202306.dta", clear
keep fid20 fincome1
duplicates drop fid20, force
tempfile fincome
save `fincome'

use `v2', clear
merge m:1 fid20 using `fincome', keep(master match) nogen
save "/Users/amberwong/Downloads/v2_2020.dta", replace

mvdecode _all, mv(-1)
mvdecode _all, mv(-2)
mvdecode _all, mv(-8)
mvdecode _all, mv(-9)

* F: Calculate weekly family tutoring hours and parent education categories
capture confirm variable wf401_s_1hour
if !_rc {
  replace wf401_s_1hour = . if wf401_s_1hour < 0
  replace wf401_s_2hour = . if wf401_s_2hour < 0
  replace wf401_s_3hour = . if wf401_s_3hour < 0
  replace wf401_s_4hour = . if wf401_s_4hour < 0
  replace wf401_s_5hour = . if wf401_s_5hour < 0
  egen tutor_hour = rowtotal(wf401_s_1hour wf401_s_2hour wf401_s_3hour wf401_s_4hour wf401_s_5hour)
}

* Father Education 3 categories
capture confirm variable father_highest_edu
gen father_edu_3cat = .
replace father_edu_3cat = 1 if father_highest_edu == 1
replace father_edu_3cat = 2 if father_highest_edu == 2
replace father_edu_3cat = 2 if father_highest_edu == 3
replace father_edu_3cat = 3 if father_highest_edu > 3 
label define edu3_lbl 0 "No schooling" 1 "< 12 years" 2 ">= 12 years"
label values father_edu_3cat edu3_lbl
label variable father_edu_3cat "Father's Education Level (3 Categories)"


* Mother Education 3 categories
capture confirm variable mother_highest_edu
gen mother_edu_3cat = .
replace mother_edu_3cat = 1 if mother_highest_edu == 1
replace mother_edu_3cat = 2 if mother_highest_edu == 2
replace mother_edu_3cat = 2 if mother_highest_edu == 3
replace mother_edu_3cat = 3 if mother_highest_edu > 3 
label values mother_edu_3cat edu3_lbl
label variable mother_edu_3cat "Mother's Education Level (3 Categories)"


save "/Users/amberwong/Downloads/v2_2020.dta", replace

* Final preserve & export keeping ALL merged and constructed variables
preserve
order pid age gender sibship_size n_brothers n_sisters birth_order_num avg_age_spacing ///
      fid20 cid20 urban20 pid_f pid_m father_highest_edu mother_highest_edu father_edu_3cat mother_edu_3cat fincome1 ///
      qk7m qk701m qq701a qn2 qn201_b qn3 pt1 pt2 pt201 pt3 pt301 pt4 pt401 pt5 pt501 pt8 qk6 ///
      wc1 wd501a wd501b wd502a wd503a wd504a wd501b wb202 wb203 wc3n wd4 wd402 ///
      wt1 wt2 wt3 wt4 wt5 wt6 wt7 wt8 wt201 wt301 wt401 wt501 wt601 wt701 wd2 ///
      wf4_s_1 wf4_s_2 wf4_s_3 wf4_s_4 wf4_s_5 wf401_s_1hour wf401_s_2hour wf401_s_3hour wf401_s_4hour wf401_s_5hour tutor_hour

capture destring cid20, replace force
capture destring qk701m, replace force

save "/Users/amberwong/Downloads/v3_2020.dta", replace
restore

* Done Data Cleaning for 2020

* Preliminary Analyses*
**tier 2 construction*
recode qk7m (1=1) (5=0), gen(qk7m_bin)
sem (tier2 -> wd501a, ) (tier2 -> wd502a, ) (tier2 -> wd503a, ) (tier2 -> qk7m_bin, ), latent(tier2 ) nocapslatent
predict tier2, latent(tier2)

replace wf4_s_1 = . if wf4_s_1 == 78
gen home_tutor = (wf4_s_1 > 0) if !missing(wf4_s_1) & wf4_s_1 >= 0
replace home_tutor = 0 if wf4_s_1 == .


*tier 3 construction*
gen academic_tut = (wt1 == 1 | wt2 == 1 | wt3 == 1) if !missing(wt1, wt2, wt3)
gen talent_tut = (wt4 == 1) if !missing(wt4)
gen others_tut = (wt5 == 1 | wt7 == 1) if !missing(wt5, wt7)
gen tier3 = academic_tut + talent_tut + others_tut
egen tier3_z = std(tier3)

*tier 4*
egen wd4_z = std(wd4)

gen sib_group = (sibship_size >= 1) if !missing(sibship_size) & sibship_size >= 0


xtile fincome1_q = fincome1 if fincome1 >= 0 & !missing(fincome1), nq(4)
bysort sib_group: tabstat tier2 tier3_z wd4_z, by(fincome1_q) stat(count mean sd)

*listwise deletion*
mcartest fincome1_q tier2 tier3_z wd4_z father_edu_3cat mother_edu_3cat urban20 age gender
gen insample = !missing(fincome1_q, tier2, tier3_z, wd4_z, father_edu_3cat, mother_edu_3cat, urban20, age, gender)

*update variables*
sem (Tier2_n -> wd501a, ) (Tier2_n -> wd502a, ) (Tier2_n -> wd503a, ) (Tier2_n -> qk7m_bin, ) if insample == 1, method(mlmv) standardized latent(Tier2_n ) nocapslatent
estat gof, stat(all)
predict tier2_n if insample == 1, latent
egen tier2_nz = std(tier2_n) if insample == 1

gen tier3_n = academic_tut + talent_tut + others_tut if insample == 1
egen tier3_nz = std(tier3_n)

gen tier4_n = wd4 if insample == 1
egen tier4_nz = std(tier4_n)

**H1**
tab wd501a if insample == 1
tab wd502a if insample == 1
tab wd503a if insample == 1
tab qk7m_bin if insample == 1
tab tier3_n 
tab tier4_n 

**H2**
by fincome1_q: tabstat tier2_nz tier3_nz tier4_nz, stat(count mean sd min max)
graph bar tier2_nz tier3_nz tier4_nz, over(fincome1_q) ///
    bar(1, bcolor(navy)) bar(2, bcolor(teal)) bar(3, bcolor(maroon)) ///
    legend(order(1 "Tier 2 (Basic schooling)" 2 "Tier 3 (Enrichment)" 3 "Tier 4 (Saving)") pos(6) row(1)) ///
    ytitle("Standardized Tier Score") ///
    b1title("Family Income Quartile (fincome1_q)") ///
    title("Mean Resource Tier Scores by Income Quartile")

regress tier2_nz i.fincome1_q i.father_edu_3cat i.mother_edu_3cat i.urban20 age i.sib_group 
regress tier3_nz i.fincome1_q i.father_edu_3cat i.mother_edu_3cat i.urban20 age i.sib_group 
regress tier4_nz i.fincome1_q i.father_edu_3cat i.mother_edu_3cat i.urban20 age i.sib_group 
