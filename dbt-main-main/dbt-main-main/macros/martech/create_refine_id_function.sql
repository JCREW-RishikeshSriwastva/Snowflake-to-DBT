{% macro create_refine_id_function() %}

CREATE OR REPLACE FUNCTION {% if target.name == "qa" %} QA_DATASTORE.{{ target.schema }}.refine_id(str varchar)
{% elif target.name == "prod" %} PROD_DATASTORE.INTERMEDIATE.refine_id(str varchar)
{% else %} {{ target.database }}.{{ target.schema }}.refine_id(str varchar)
{% endif %}
    RETURNS VARCHAR
    LANGUAGE PYTHON
    RUNTIME_VERSION = '3.11'
    HANDLER = 'refine_id'
AS $$
from typing import Dict, Union, Any, Set, Tuple, List

def split_cat_hierarchy(cat:str):
    splitted_cat = cat.split('|')
    
    ttop=None
    tsub=None
    if len(splitted_cat) == 4:
        ttop = splitted_cat[3]
    elif len(splitted_cat) == 5:
        ttop = splitted_cat[3]
        tsub = splitted_cat[4]

    (lgender, lcat, ltype, ltop, lsub) = (splitted_cat[0],splitted_cat[1], splitted_cat[2], ttop, tsub )
    #print("split_cat_hier-->",(lgender, lcat, ltype, ltop, lsub))
    return (lgender, lcat, ltype, ltop, lsub)

def process_remove_structs(gender:str, cat:str, type:str, top:Union[str, None], sub:Union[str,None]) -> str:
    
    result = None
    lgender = gender[:-1] # this is perl chop - want to take off the last char of string

    if sub is not None:

        tilda_rem = f"{gender}~{cat}~{type}~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{gender}~{type}~{top}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{gender}~{top}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{gender}~{type}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        #note - using lgender below
        tilda_rem = f"{lgender}~{cat}~{type}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{lgender}~{type}~{top}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{lgender}~{top}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{lgender}~{type}~"
        dash_rem = tilda_rem.replace('~','-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        result = f"{gender}|{cat}|{type}|{top}|{sub}" # $out = "$g|$cat|$type|$top|$sub";
    else:
        sub = top
        tilda_rem = f"{gender}~{cat}~{type}~"
        sub = sub.replace(tilda_rem,"")

        tilda_rem = f"{gender}~{type}~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{gender}~na~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        #note - using lgender below
        tilda_rem = f"{lgender}~{cat}~{type}~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{lgender}~{type}~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        tilda_rem = f"{lgender}~na~"
        dash_rem = tilda_rem.replace('~', '-')
        sub = sub.replace(tilda_rem,"")
        sub = sub.replace(dash_rem, "")

        result = f"{gender}|{cat}|{type}|{sub}" #out = "$g|$cat|$type|$sub";

    redundant_prefixes = ['|boys-', '|boy-pants-','|boy-sweats-','|boy-','|shopall-'
                          ,'|girls-all-', '|girls-dresses-', '|girls-leggings-','|girls-pajamas-'
                          ,'|girls-shopall-','|girls-sweats-', '|girls-swim-', '|girls-tops-'
                          ,'|men-', '|more-accessories~' , '|women-all-', '|women-pajama-', '|women-shopall-'
                          ,'|womens-shopall-','|women-sweatshirts-', '|women-swimwear-', '|women-' ]

    transforms = [('boys|categories|accessories|shoessocks','boys|categories|accessories|shoes-socks'),
                  ('boys|categories|accessories|tiesaccessories' ,'boys|categories|accessories|ties-accessories'),
                  ('girls|categories|accessories|shoes-socks' , 'girls|categories|accessories|shoes'),
                  ('mens|categories|accessories|shoessneakers', 'mens|categories|accessories|shoes'),
                  ('womens|categories|accessories|hats-scarves', 'womens|categories|accessories|hats'),
                  ('womens|categories|accessories|sunglasses-blue-light-glasses', 'womens|categories|accessories|sunglasses-bluelight-glasses')]

    for prefix in redundant_prefixes:
        if prefix in result:
            result = result.replace(prefix, '|')

    for (st, dt) in transforms:
        if st in result:
            result = result.replace(st,dt)
            print("found transformed -->", st, dt , result)

    #print("updated cat_id after refine_id -->",result)
    return result

def refine_id(input_cat: str):

    replace_elements = [('-and-','-'), ('--', '-'), ('&', '-'), ('bagwallets','bags-wallets'),
                        ('bowties', 'bow-ties'), ('flipflops', 'flip-flops'), 
                        ('tiespocketsquares', 'ties-pocket-squares'), ('pocketsquares', 'pocket-squares'), (' ', '-') ]

    for (s1, d1) in replace_elements:
        input_cat = input_cat.replace(s1,d1)

    # now take above and refine further
    (gender, cat, type, top, sub) = split_cat_hierarchy(input_cat)

    if top is None and sub is None:
        return input_cat
    else:
        input_cat = process_remove_structs(gender, cat, type, top, sub)
        return input_cat
$$


{% endmacro %}