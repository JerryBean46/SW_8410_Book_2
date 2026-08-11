// Chapter-based numbering for books with appendix support
#let equation-numbering = it => {
  let pattern = if state("appendix-state", none).get() != none { "(A.1)" } else { "(1.1)" }
  numbering(pattern, counter(heading).get().first(), it)
}
#let callout-numbering = it => {
  let pattern = if state("appendix-state", none).get() != none { "A.1" } else { "1.1" }
  numbering(pattern, counter(heading).get().first(), it)
}
#let subfloat-numbering(n-super, subfloat-idx) = {
  let chapter = counter(heading).get().first()
  let pattern = if state("appendix-state", none).get() != none { "A.1a" } else { "1.1a" }
  numbering(pattern, chapter, n-super, subfloat-idx)
}
// Theorem configuration for theorion
// Chapter-based numbering (H1 = chapters)
#let theorem-inherited-levels = 1

// Appendix-aware theorem numbering
#let theorem-numbering(loc) = {
  if state("appendix-state", none).at(loc) != none { "A.1" } else { "1.1" }
}

// Theorem render function
// Note: brand-color is not available at this point in template processing
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  block(
    width: 100%,
    inset: (left: 1em),
    stroke: (left: 2pt + black),
  )[
    #if full-title != "" and full-title != auto and full-title != none {
      strong[#full-title]
      linebreak()
    }
    #body
  ]
}
// Some definitions presupposed by pandoc's typst output.
#let content-to-string(content) = {
  if content.has("text") {
    content.text
  } else if content.has("children") {
    content.children.map(content-to-string).join("")
  } else if content.has("body") {
    content-to-string(content.body)
  } else if content == [ ] {
    " "
  }
}

#let horizontalrule = line(start: (25%,0%), end: (75%,0%))

#let endnote(num, contents) = [
  #stack(dir: ltr, spacing: 3pt, super[#num], contents)
]

#show terms.item: it => block(breakable: false)[
  #text(weight: "bold")[#it.term]
  #block(inset: (left: 1.5em, top: -0.4em))[#it.description]
]

// Some quarto-specific definitions.

#show raw.where(block: true): set block(
    fill: luma(230),
    width: 100%,
    inset: 8pt,
    radius: 2pt
  )

#let block_with_new_content(old_block, new_content) = {
  let fields = old_block.fields()
  let _ = fields.remove("body")
  if fields.at("below", default: none) != none {
    // TODO: this is a hack because below is a "synthesized element"
    // according to the experts in the typst discord...
    fields.below = fields.below.abs
  }
  block.with(..fields)(new_content)
}

#let empty(v) = {
  if type(v) == str {
    // two dollar signs here because we're technically inside
    // a Pandoc template :grimace:
    v.matches(regex("^\\s*$")).at(0, default: none) != none
  } else if type(v) == content {
    if v.at("text", default: none) != none {
      return empty(v.text)
    }
    for child in v.at("children", default: ()) {
      if not empty(child) {
        return false
      }
    }
    return true
  }

}

// Subfloats
// This is a technique that we adapted from https://github.com/tingerrr/subpar/
#let quartosubfloatcounter = counter("quartosubfloatcounter")

#let quarto_super(
  kind: str,
  caption: none,
  label: none,
  supplement: str,
  position: none,
  subcapnumbering: "(a)",
  body,
) = {
  context {
    let figcounter = counter(figure.where(kind: kind))
    let n-super = figcounter.get().first() + 1
    set figure.caption(position: position)
    [#figure(
      kind: kind,
      supplement: supplement,
      caption: caption,
      {
        show figure.where(kind: kind): set figure(numbering: _ => {
          let subfloat-idx = quartosubfloatcounter.get().first() + 1
          subfloat-numbering(n-super, subfloat-idx)
        })
        show figure.where(kind: kind): set figure.caption(position: position)

        show figure: it => {
          let num = numbering(subcapnumbering, n-super, quartosubfloatcounter.get().first() + 1)
          show figure.caption: it => block({
            num.slice(2) // I don't understand why the numbering contains output that it really shouldn't, but this fixes it shrug?
            [ ]
            it.body
          })

          quartosubfloatcounter.step()
          it
          counter(figure.where(kind: it.kind)).update(n => n - 1)
        }

        quartosubfloatcounter.update(0)
        body
      }
    )#label]
  }
}

// callout rendering
// this is a figure show rule because callouts are crossreferenceable
#show figure: it => {
  if type(it.kind) != str {
    return it
  }
  let kind_match = it.kind.matches(regex("^quarto-callout-(.*)")).at(0, default: none)
  if kind_match == none {
    return it
  }
  let kind = kind_match.captures.at(0, default: "other")
  kind = upper(kind.first()) + kind.slice(1)
  // now we pull apart the callout and reassemble it with the crossref name and counter

  // when we cleanup pandoc's emitted code to avoid spaces this will have to change
  let old_callout = it.body.children.at(1).body.children.at(1)
  let old_title_block = old_callout.body.children.at(0)
  let children = old_title_block.body.body.children
  let old_title = if children.len() == 1 {
    children.at(0)  // no icon: title at index 0
  } else {
    children.at(1)  // with icon: title at index 1
  }

  // TODO use custom separator if available
  // Use the figure's counter display which handles chapter-based numbering
  // (when numbering is a function that includes the heading counter)
  let callout_num = it.counter.display(it.numbering)
  let new_title = if empty(old_title) {
    [#kind #callout_num]
  } else {
    [#kind #callout_num: #old_title]
  }

  let new_title_block = block_with_new_content(
    old_title_block,
    block_with_new_content(
      old_title_block.body,
      if children.len() == 1 {
        new_title  // no icon: just the title
      } else {
        children.at(0) + new_title  // with icon: preserve icon block + new title
      }))

  align(left, block_with_new_content(old_callout,
    block(below: 0pt, new_title_block) +
    old_callout.body.children.at(1)))
}

// 2023-10-09: #fa-icon("fa-info") is not working, so we'll eval "#fa-info()" instead
#let callout(body: [], title: "Callout", background_color: rgb("#dddddd"), icon: none, icon_color: black, body_background_color: white) = {
  block(
    breakable: false, 
    fill: background_color, 
    stroke: (paint: icon_color, thickness: 0.5pt, cap: "round"), 
    width: 100%, 
    radius: 2pt,
    block(
      inset: 1pt,
      width: 100%, 
      below: 0pt, 
      block(
        fill: background_color,
        width: 100%,
        inset: 8pt)[#if icon != none [#text(icon_color, weight: 900)[#icon] ]#title]) +
      if(body != []){
        block(
          inset: 1pt, 
          width: 100%, 
          block(fill: body_background_color, width: 100%, inset: 8pt, body))
      }
    )
}


// syntax highlighting functions from skylighting:
/* Function definitions for syntax highlighting generated by skylighting: */
#let EndLine() = raw("\n")
#let Skylighting(fill: none, number: false, start: 1, sourcelines) = {
   let blocks = []
   let lnum = start - 1
   let bgcolor = rgb("#f1f3f5")
   for ln in sourcelines {
     if number {
       lnum = lnum + 1
       blocks = blocks + box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, text(fill: rgb("#aaaaaa"), [ #lnum ]))
     }
     blocks = blocks + ln + EndLine()
   }
   block(fill: bgcolor, width: 100%, inset: 8pt, radius: 2pt, blocks)
}
#let AlertTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let AnnotationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let AttributeTok(s) = text(fill: rgb("#657422"),raw(s))
#let BaseNTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let BuiltInTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let CharTok(s) = text(fill: rgb("#20794d"),raw(s))
#let CommentTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let CommentVarTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ConstantTok(s) = text(fill: rgb("#8f5902"),raw(s))
#let ControlFlowTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let DataTypeTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DecValTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DocumentationTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ErrorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let ExtensionTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let FloatTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let FunctionTok(s) = text(fill: rgb("#4758ab"),raw(s))
#let ImportTok(s) = text(fill: rgb("#00769e"),raw(s))
#let InformationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let KeywordTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let NormalTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let OperatorTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let OtherTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let PreprocessorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let RegionMarkerTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let SpecialCharTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let SpecialStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let StringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let VariableTok(s) = text(fill: rgb("#111111"),raw(s))
#let VerbatimStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let WarningTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))



#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 1,
  lang: "en",
  region: "US",
  font: none,
  fontsize: 11pt,
  title-size: 1.5em,
  subtitle-size: 1.25em,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: none,
  linestretch: 1,
  sectionnumbering: none,
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  doc,
) = {
  // Set document metadata for PDF accessibility
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()
  set par(
    justify: true,
    leading: linestretch * 0.65em
  )
  set text(lang: lang,
           region: region,
           size: fontsize)
  set text(font: font) if font != none
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont) if codefont != none

  set heading(numbering: sectionnumbering)

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none
  show link: this => {
    if filecolor != none and type(this.dest) == label {
      text(this, fill: rgb(content-to-string(filecolor)))
    } else {
      text(this)
    }
   }

  let has-title-block = title != none or (authors != none and authors != ()) or date != none or abstract != none
  if has-title-block {
    place(
      top,
      float: true,
      scope: "parent",
      clearance: 4mm,
      block(below: 1em, width: 100%)[

        #if title != none {
          align(center, block(inset: 2em)[
            #set par(leading: heading-line-height) if heading-line-height != none
            #set text(font: heading-family) if heading-family != none
            #set text(weight: heading-weight)
            #set text(style: heading-style) if heading-style != "normal"
            #set text(fill: heading-color) if heading-color != black

            #text(size: title-size)[#title #if thanks != none {
              footnote(thanks, numbering: "*")
              counter(footnote).update(n => n - 1)
            }]
            #(if subtitle != none {
              parbreak()
              text(size: subtitle-size)[#subtitle]
            })
          ])
        }

        #if authors != none and authors != () {
          let count = authors.len()
          let ncols = calc.min(count, 3)
          grid(
            columns: (1fr,) * ncols,
            row-gutter: 1.5em,
            ..authors.map(author =>
                align(center)[
                  #author.name \
                  #author.affiliation \
                  #author.email
                ]
            )
          )
        }

        #if date != none {
          align(center)[#block(inset: 1em)[
            #date
          ]]
        }

        #if abstract != none {
          block(inset: 2em)[
          #text(weight: "semibold")[#abstract-title] #h(1em) #abstract
          ]
        }
      ]
    )
  }

  if toc {
    let title = if toc_title == none {
      auto
    } else {
      toc_title
    }
    block(above: 0em, below: 2em)[
    #outline(
      title: toc_title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  doc
}

#set table(
  inset: 6pt,
  stroke: none
)
#let brand-color = (:)
#let brand-color-background = (:)
#let brand-logo = (:)

#set page(
  paper: "us-letter",
  margin: (x: 1.25in, y: 1.25in),
  numbering: "1",
  columns: 1,
)
// Logo is handled by orange-book's cover page, not as a page background
// NOTE: marginalia.setup is called in typst-show.typ AFTER book.with()
// to ensure marginalia's margins override the book format's default margins
#import "@preview/orange-book:0.7.1": book, part, chapter, appendices

#show: book.with(
  title: [Measurement and Scale Development for Social Work and the Social Sciences],
  author: "Natasha K. Bowen, Jerry Bean",
  date: "2026-08-08",
  main-color: brand-color.at("primary", default: blue),
  logo: {
    let logo-info = brand-logo.at("medium", default: none)
    if logo-info != none { image(logo-info.path, alt: logo-info.at("alt", default: none)) }
  },
  outline-depth: 3,
)


// Reset Quarto's custom figure counters at each chapter (level-1 heading).
// Orange-book only resets kind:image and kind:table, but Quarto uses custom kinds.
// This list is generated dynamically from crossref.categories.
#show heading.where(level: 1): it => {
  counter(figure.where(kind: "quarto-float-fig")).update(0)
  counter(figure.where(kind: "quarto-float-tbl")).update(0)
  counter(figure.where(kind: "quarto-float-lst")).update(0)
  counter(figure.where(kind: "quarto-callout-Note")).update(0)
  counter(figure.where(kind: "quarto-callout-Warning")).update(0)
  counter(figure.where(kind: "quarto-callout-Caution")).update(0)
  counter(figure.where(kind: "quarto-callout-Tip")).update(0)
  counter(figure.where(kind: "quarto-callout-Important")).update(0)
  counter(math.equation).update(0)
  it
}

= 
<section>
#figure([
#box(image("Gardens_widescreen.jpg"))
], caption: figure.caption(
position: bottom, 
[
The Garden of Constants at Ohio State
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)


A note about the #strong[Garden of Constants] from an OSU post:

Barbara Grygutis's 1993 installation Garden of Constants, found just outside of The Ohio State University's Dreese Laboratory, reflects on the relationship between math, science and art by offering mathematical symbols as objects of aesthetic beauty. As Grygutis once said in an interview, the installation is “a garden that invites and encourages us to ponder the meaning of numbers in our lives.” One part of the artwork is a series of large sculptures in the shapes of the 10 Arabic numerals that serve as the basis for the written representation of mathematical concepts. The sculptures vary based on their mathematical properties, creating a puzzle of sorts for viewers. As Professor Bradley D. Clymer explained, “All of the turquoise numbers are noncomposite numbers… Perfect squares and perfect cubes are lying down to be viewed from above. Perfect powers of two are constructed from granite because they represent digit places for binary number codes.”

The second element of Garden of Constants is embedded into the stonework around the larger sculptures. Grygutis surrounded the towering numerals with small gray bricks, each with a mathematical constant chiseled into its face such as “c,” the speed of light (299,792,458 meter); “2.7182…,” Euler's number (the base of natural logarithms); and “ε0,” the electric constant. These constants that give Grygutis's installation its name, were chosen for inclusion in the artwork based on their significance to modern mathematics and science by faculty members in Ohio State's Department of Computer Science and Engineering.

Finally, we think The Garden of Constants is a good place for inspiration about measurement which is defined as 'the assignment of numbers, symbols, or labels to human behavior according to explicit rules'. Measurement lets us translate intangible ideas --- like happiness, income inequality, or social trust --- into concrete, analyzable data.

= Introduction
<introduction>
Measurement is a core element of social science research. Without measurement, science cannot occur; without #emph[high-quality] measurement, #emph[good] science cannot occur. The fact that measures are used in practice as well as research in many fields increases the importance of scale developers having a deep understanding and appreciation of measurement. The training of researchers in the science of measurement, therefore, should go well beyond the basics of measurement level, double-barreled questions, and three types of validity. This book is an advanced measurement text that can be used in a linear manner to structure measurement courses or rigorous scale development efforts. Alternatively, it can be used in more selective manner, for example, as a guide for specific measurement tasks such as cognitive testing or item response theory (IRT) analyses, or as a resource for evaluating the quality of existing measures. The text stresses the responsibility of researchers to continuously consider the ethics, fairness, and potential consequences of the misuse of measures. Readers will come away with a clear sense of their duty to be ethical and rigorous in their measurement research.

Measurement is vast topic area; the content of this book, in contrast, is focused on certain types of measures and one desirable mixed methods series of scale development steps. First, we focus on the development of quantitative measures, that is, measures for which responses are represented with numbers in a dataset. Second, we focus on measures of constructs that are useful for research and practice in applied disciplines including (but not limited to) social work, counseling, public health, nursing, psychology, sociology, and education. Even more specifically, our content applies best to measures of attitudes, behaviors, feelings, perceptions, experiences, well-being, and mental health, as opposed to economic, biological, or academic performance. Therefore, we are interested in measures of constructs such as political attitudes, neighborhood characteristics, parenting beliefs or behavior, use of public transportation, emotional well-being, school climate, satisfaction with patient care, relationship quality, experiences with microaggressions, etc., but not in measures of state economic performance or biological markers of stress.

The course does not teach basic measurement content, nor does it provide a survey of all existing ways to combine or execute the major steps of scale development. We lay out a rigorous and empirically supported scale development process from defining a construct to conducting sophisticated quantitative tests of whether the meaning of scores from a scale differ across demographic groups. The goal is to equip readers with skills and knowledge they can apply to create, evaluate, and defend the quality and appropriateness of the measures they use in research and practice settings. Readers who are unfamiliar with the open-source program R @R-base and RStudio @rstudio_2026 will also gain skills for conducting the covered analyses independently in R. By the end of the book, readers should:

+ Understand the centrality of measurement to all social science research;
+ Understand “measurement validity” as score validation through an argument-based process;
+ Have the qualitative skills necessary to define constructs and operationalize them through preliminary items and response sets;
+ Have the qualitative skills necessary to collect and interpret data from expert review and cognitive interviewing;
+ Have the skills necessary to use the R platform to conduct a sequence of statistical analyses for developing and testing measures starting with preliminary statistical analyses of items and scales and exploratory factor analysis;
+ Have the skills necessary to conduct and interpret confirmatory factor analyses (CFA) to confirm or modify a measurement model;
+ Have the skills necessary to conduct and interpret IRT analyses to determine or modify the adequacy of a measurement model;
+ Be able to identify and critique analysis methods and measures discussed in publications in their topic areas;
+ Have the skills to conduct CFA tests of measurement invariance of items and scales;
+ Have the skills to conduct IRT tests of differential functioning of items and scales;
+ Understand how CFA and IRT can be used as complementary approaches to score validation;
+ Be prepared to implement best practices for conducting and reporting the range of qualitative and quantitative techniques covered in the course;
+ Be prepared to emphasize rigor and fairness in the development and use of scales in practice and research

To support the acquisition of skills and knowledge necessary for carrying out measurement projects, we include guidelines and examples of processes and tools for carrying out a series of critical initial qualitative steps in scale development. The qualitative components inform subsequent quantitative steps that are explained and demonstrated through “vignettes.” Vignettes are self-contained resources that explain analysis methods, provide annotated R code and output, and discuss implications of results. R code “shells” are also provided; readers can directly use the shells for their own analyses by modifying the syntax to refer to their variables, datasets, and models. Additional readings and resources are provided for each topic; they reinforce and expand upon what we cover in the course.

Major activities covered in the course include defining the construct, conducting a literature review, generating items, obtaining expert reviews, conducting cognitive testing and ecological testing, collecting preliminary data, and conducting a sequence of increasingly sophisticated statistical tests: classical test theory, reliability, exploratory factor analysis, confirmatory factor analysis, measurement invariance, item response theory, differential item and scale functioning. Multiple imputation for missing values and power analysis for CFA and IRT are also introduced as advanced topics.

== Measurement and Scale Development
<measurement-and-scale-development>
=== Basic Terminology
<basic-terminology>
Not only are there many specialized concepts in the measurement literature, but different researchers often use different vocabulary for the same concepts. We will use the term #strong[construct] for the phenomenon a researcher wants to measure. Some examples were provided above: e.g., school climate, satisfaction with patient care, relationship quality. (Others may use the term #strong[concept] instead of construct, but we'll use #strong[concept] a little differently.) A #strong[scale] is a set of questions designed to collectively capture a construct so scores can be used in practice and/or research. Other frequently used terms for a set of questions designed to measure a construct include #strong[instrument, questionnaire, measure, test, and rating scale]. The “questions” used to measure a construct are not actually always questions; they can be statements, phrases, or even single words depending on the question's response options and stem. We often use the term #strong[item] to refer to a question or statement on a scale. We will use the term #strong[concept] to refer to the more narrow idea captured in a single item on a scale measuring a broader construct.

#strong[Operationalization] is the path from defining a construct to creating items that generate scores that validly represent the construct. The initial steps of the process covered in this course focus on operationalization of the construct. Later steps focus on statistical testing of the performance of scores. Appendix A presents a long vocabulary checklist for the course. You can check off terms as we go. By the end of the course, if you pay attention, you will know them all.

== Argument-Based Validation
<argument-based-validation>
This course is structured around the argument-based approach to validation that has been promoted for decades by measurement scholars in education and psychology @wainer_1988@kane_1992. The topic receives considerable attention in the authoritative Standards for Educational and Psychological Testing @aera_2014. Each scale development activity we cover in the course contributes to the validity argument for a new scale. Inherent in the idea of building a validity argument are numerous assumptions conveyed in the quotes below from prominent measurement scholars. (Note that measurement scholars in education and psychology often use the word #strong[test] for what we will call a #strong[scale] or #strong[measure].)

#quote(block: true)[
Validity refers to the degree to which evidence and theory support the interpretations of test scores for proposed uses of tests. . . . It is the interpretations of test scores for proposed uses that are evaluated, not the test itself @aera_2014[p.~11].
]

In other words, instead of perceiving validity as a quality of a scale itself, validity pertains to the use of scores obtained from a scale. More specifically:

#quote(block: true)[
The key validity issues are the intepretability, relevance, and utility of scores, the import or value implications of scores as a basis for action, and the functional worth of scores in terms of social consequences of their use @messick_1988[p.~33].
]

#cite(<kane_1992>, form: "prose") discussed argument-based validity as an approach to validation and emphasized “interpretive arguments”:

#quote(block: true)[
The intepretation \[of test scores\] involves an argument leading from the scores to score-based statements or decisions, and the validity of the interpretation depends on the plausibility of this interpretive argument (p.~527).
]

In other words, the researcher's job is to provide credible evidence that scores ultimately generated from their measures are appropriate for their intended purpose, respondents, and settings. In applied social sciences, the use of scores from measures has social consequences: scores are used to make decisions about the distribution of resources and services (Source). For example, they can determine student educational placements, access to mental health services, who receives financial assistance, which programs and services are funded, and who gets a job. Researchers creating scales whose scores are used for this type of decision-making clearly have an ethical responsibility to provide a sound interpretive argument.

Although much of the early literature on argument-based validity focused on applied uses of scores in settings such as schools, validation is also essential for scales developed primarily for research. Researchers use measures to describe beliefs, attitudes, behaviors, health, services, well-being, experiences, and needs of individuals, groups, and communities. They also generate conclusions about causes, consequences of scores, and relationships among scores from multiple scales. Those conclusions may be used to describe and compare populations, guide policy decisions, support political positions, and design interventions, theory, and future research. Whether developing a scale for practice, research, or both, articulating its purpose and potential consequences should occur in the earliest stages of development and throughout the entire argument-based process.

Other important elements of argument-based validation are the unitary view of construct validity @angoff_1988@messick_1988 and the complexity of the process of building the argument @aera_2014@messick_1988. The unitary concept of construct validity suggests that all sources and strategies of validation contribute to one overarching concept of validation. Evidence of “types” of validity traditionally ascribed to scales themselves (for example, content, criterion, discriminant, concurrent, and construct validity) contribute to the validity argument, but “construct validity comprises all of validity” @angoff_1988[p.~25]. Although #cite(<kane_1992>, form: "prose") conceived of argument-based validation as a more general process than construct validation, we use them interchangeably when discussing the scale development process.

Building a compelling validation argument is an ongoing, multifaceted process of producing validity evidence @aera_2014@kane_1992@messick_1988[)]. It may include different combinations of steps and activities depending on the nature of the construct, the setting and population for which it is being developed, and its intended uses in decision-making. For example, the steps for developing a plausible argument for the valid use of scores from a scale for elementary school students will necessarily be different from the steps for a scale measuring neighborhood collective efficacy designed primarily for research. The emphasis on the interpretations and consequences of using scores from a scale in practice or research adds to the burden of validation because the intended uses of scores may differ across settings and populations and purposes. Each setting and purpose may require context-specific evidence of validity @messick_1988\; and settings, purposes, interpretations, assumptions, and even constructs, can change over time. Therefore, construct validation is a complex and possibly unending process @messick_1988.

As with all good social science research, theory plays a critical role in scale development. Theory shapes the definition of the construct to be measured, the articulation of the purpose of scale scores, and the kinds of evidence needed to make a compelling validation argument. Among other things, validation can include theoretical evidence that items on a scale capture all domains of a defined construct, statistical evidence that scores have expected relationships to scores from measures of related constructs, and qualitative evidence that the scale is valuable in practice or research.

== Steps in the Scale Development Process
<steps-in-the-scale-development-process>
Multiple scale development sequences have been proposed in the literature. They vary in length, detail, and terminology. A simple 10-step process was proposed in the 5th edition of a popular measurement book @devellis_2021. It starts with deciding what to measure, and proceeds through item generation, choosing response options, expert review, cognitive interviewing, deciding whether to include validation items, preliminary data collection and evaluation, reliability tests to determine scale length, and ends with factor analysis.

Another approach lists 16 steps, starting with the purpose of the instrument and proceeding through, a literature review focused on existing scales, three steps related to construct definition, several steps on generating items, developin instructions for the scale, pre-piloting for respondent feedback, piloting for initial data analysis, revising, conducting a larger pilot for more advanced statistical analysis, and creating a manual.

Major steps for building the validity argument covered in this book come from the authors' extensive experiences with scale development and testing.

- Construct definition
- Literature Review
- Item generation
- Expert review
- Cognitive testing
- Ecological testing
- Data collection
- Preliminary univariate analysis
- Exploratory factor analysis
- Confirmatory factor analysis
- Item response theory
- Measurement invariance/Differential functioning analysis

Important themes throughout the process are the role of theory, research ethics, and fairness in how scores are ultimately used to make decisions affecting people. Although the course advances through these simple-looking tasks in a relatively linear fashion, in reality the process looks more like Figure 1 (for just the first three tasks listed!).

#figure([
#box(image("measurement_iterations.png"))
], caption: figure.caption(
position: bottom, 
[
Figure 1. Iterative Process of Scale Development (First Three Steps)
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)
<fig-label>


== Measurement Frameworks
<measurement-frameworks>
The final section in this introduction is to briefly describe the three measurement frameworks we will address in the class. In this section, we provide a brief overview of the history of the frameworks and highlight seminal contributions. Each framework is described in more detail in following chapters.

=== Classical Test Theory
<classical-test-theory>
Classical Test Theory (CTT) is a foundational psychometric framework used to evaluate tests and questionnaires. It posits that an Observed Score (X) is the sum of a True Score (T) and unsystematic Error (E): $X = T + E$. This foundational model led to the development of ways to estimate reliability --- the ratio of true variance to observed variance --- and a standard error of measurement @allen_yen_2002.

History and Key Highlights @traub_1997@devellis_2006@crocker_algina_1986:

- The roots of CTT date back to the late 19th and early 20th centuries, emerging from the need to measure human traits like intelligence while accounting for measurement error.
- 1904 (The Genesis): Charles Spearman introduced the concept of correcting correlation coefficients for attenuation due to measurement error, widely considered the birth of CTT.
- 1920s -- 1930s (Elaboration): Theorists like Truman Lee Kelley and George Udny Yule expanded on Spearman's foundation, developing formulas to calculate the reliability and validity of tests.
- 1937 (Kuder-Richardson): The introduction of the Kuder-Richardson Formulas provided a method to estimate test reliability without needing to split a test in half twice.
- 1940s -- 1950s (Lower Bounds to Reliability): Louis Guttman proposed the idea of lower bounds to reliability, paving the way for modern consistency measures.
- 1968 (Culmination): The theory was formalized into a rigorous mathematical system by Frederic Lord and Melvin Novick in their seminal text, Statistical Theories of Mental Test Scores.
- Assumptions and Limitations: CTT assumes that measurement errors are random, have a mean of zero, and are entirely uncorrelated with true scores. A major limitation of CTT is that its item statistics (like difficulty and discrimination) are sample-dependent. Because the metrics are bound to the specific group of test-takers used to pilot the test, comparisons can be difficult across different populations. This limitation drove the development of modern alternatives like Item Response Theory (IRT).
- Although IRT is now often preferred for large-scale standardized testing, CTT remains widely used in clinical, educational, and organizational research due to its ease of implementation.

=== Item Response Theory
<item-response-theory>
In many ways, Item Response Theory (IRT) was developed to address short-comings in the CTT model. It is a modern model testing framework that measures underlying traits by modeling the probability that a person will answer an item correctly on test or will endorse a particular response category in the case of a scale. Unlike older methods (like CTT), IRT separates a person's location on the trait being measured from estimated item parameters such as an item's location on the trait and an item's ability to discriminate responses.

History and Key Highlights @thissen_2020@bock_1997@hambleton_1993@wright_1997@sijtsma_2006:

- 1920s - 1930s - Early Foundations: Psychologist L.L. Thurstone introduced the idea of scaling both test-takers and items on a single quantitative continuum. He imagined item difficulty changing as children grew, laying the groundwork for latent trait measurement.
- 1940s - 1950s - Formalization: Sociologist Paul Lazarsfeld introduced the concept of "trace lines" (now called Item Characteristic Curves) to link hidden abilities to observable responses. In 1952, Frederic Lord published a foundational thesis mathematically defining these curves using normal-ogive (bell curve) models.
- 1960s - The Rasch Model: Danish mathematician Georg Rasch independently proposed a simpler model. It focused on the odds of success and required only one parameter: item difficulty. Today, this 1-Parameter Logistic (1PL) model remains highly popular for educational assessments.
- 1970s - The Computer Revolution: Before computers, IRT was too complex to use practically. The 1970s brought practical software like LOGIST. This allowed researchers to use 2-Parameter (difficulty and discrimination) and 3-Parameter (guessing) logistic models.
- 1980s - Present - Modern Applications: IRT became the gold standard for large-scale tests like the SAT and GRE. It powers Computerized Adaptive Testing (CAT), where the computer adjusts question difficulty based on a persons previous answers to questions pinpoint exact ability levels. It has become increasingly popular in many applied areas such as psychology, health care, social work, and others.

=== Confirmatory Factor Analysis
<confirmatory-factor-analysis>
Confirmatory Factor Analysis (CFA) is a statistical technique used to test whether a researcher's data fits a specific, theoretically driven measurement model. While Exploratory Factor Analysis (EFA) hunts for unknown patterns, CFA tests strict hypotheses about how observed variables map onto unobserved latent factors. In that sense it is considered to be a theory testing confirmatory method.

History and Key Highlights @brown_2015@kline_2023:

- 1904 - The Birth of Factor Analysis: Psychologist Charles Spearman invents general factor analysis. He proposed that all tests of mental ability share a single common factor, which he name "G". This starts the search for unseen concepts behind test scores.
- 1930s - 1950s - Multiple Factors (EFA): Louis Thurstone and Karl Holzinger expand Spearman's idea. They develop Exploratory Factor Analysis (EFA). EFA lets data guide the findings. The data tells the researcher which items group together, rather than testing a specific theory.
- 1969 - The Breakthrough of CFA: Karl Jöreskog formally introduces CFA. Unlike EFA, CFA requires the researcher to make a clear guess about the factor groups before looking at the data. This allows for a strict statistical test to see if the theory is correct.
- 1970s - Merging with Structural Equation Modeling (SEM): Jöreskog teams with others to merge CFA with path analysis. This creates Structural Equation Modeling (SEM). SEM allows scientists to test complex webs of cause-and-effect between unseen concepts.
- 1990s - Advanced Fit Indices: As computers grow faster, complex math becomes standard. New tests to measure "model fit" are created. Researchers start using indices like the RMSEA (Root Mean Square Error of Approximation) and CFI (Comparative Fit Index) to prove how well their models match reality.
- 2000s - Present - Modern Extensions: CFA expands into new fields. Modern milestones include Multilevel CFA (for grouped data like students inside schools), Bifactor models (for testing specific traits alongside a general trait), and Bayesian CFA (using prior knowledge to aid in smaller data sets).

== References
<references>
= R, R Packages and Data File Preliminaries
<r-r-packages-and-data-file-preliminaries>
== Introduction
<introduction-1>
All of the analyses presented in the following chapters were developed and executed in R @R-base using the RStudio Integrated Development Environment @rstudio_2026. The strengths of the R ecosystem are well-known and include:

- Statistical and research superiority: R was and continues to be built and maintained by statisticians specifically for data analysis, modeling, and hypothesis testing rather than general-purpose software development.
- The Comprehensive R Archive Network (CRAN) hosts cutting-edge academic and scientific libraries that often debut new statistical methods before other languages. As of July 2026 there were over 24,000 packages available for download on the CRAN.
- R serves as the gold standard in fields like biostatistics, clinical trials, epidemiology, and economics.It is also used extensively in educational testing and psychologal research.
- R excels in data visualization and reporting. It makes avaliable three grahics systemss, each of which has its own strengths. For example, R features #emph[ggplot2], a premier grammar-of-graphics framework for creating precise, publication-quality graphics.
- R integrates seamlessly with dynamic reporting tools like #emph[Quarto] and #emph[R Markdown] to combine code, live outputs, and narrative text into reproducible documents (this book is written entirely in #emph[Quarto]).
- R is completely #strong[free and open-source], removing expensive commercial licensing barriers for students, researchers, and enterprises. It is backed by a collaborative global community that maintains extensive documentation, tutorials, and domain-specific peer support.

More specific to our needs, the R ecosystem has packages available for psychometric analyses @mair_2018. In this book, we use a handful of specialzed packages including:

- #emph[psych]: This package offers core functions for personality, psychometric, and psychological research, including exploratory factor analysis and reliability analysis. #link("https://cran.r-project.org/web/packages/psych/index.html")
- #emph[lavaan]: This package is particularly useful for structural equation modeling (SEM) and confirmatory factor analysis (CFA). #link("https://cran.r-project.org/web/packages/lavaan/index.html")
- #emph[mirt]: This package specializes in unidimensional and multidimensional item response theory (IRT) analyses. #link("https://cran.r-project.org/web/packages/mirt/index.html")

Reference manuals and other details about the packages can be found at the links provided above.

== Installing Packages
<installing-packages>
Once you have decided which packages you need, the next step is to get them installed in your R library. There are a couple of ways to do the installation. One way is to run the #emph[install.packages] function in an R script. The syntax for installing a few of the packages we will use in the class is shown below:

- install.packages("psych") \
- install.packages("lavaan") \
- install.packages("mirt")

A second way to install a package is to use an #emph[install package] function built into #emph[RStudio]. Check the #emph[RStudio help] function that descibes how to use this process.

Note that you only have to install a package once (unless you do an update to R --- often an update requires re-installing packages). After the initial installation, a package is made available for use via the #emph[library] function as follows:

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(psych)");],
[#FunctionTok("library");#NormalTok("(mirt)");],));
#block[
#Skylighting(([#NormalTok("Loading required package: stats4");],));
]
#block[
#Skylighting(([#NormalTok("Loading required package: lattice");],));
]
#Skylighting(([#FunctionTok("library");#NormalTok("(lavaan)");],));
#block[
#Skylighting(([#NormalTok("This is lavaan 0.6-21");],
[#NormalTok("lavaan is FREE software! Please report any bugs.");],));
]
#block[
#Skylighting(([],
[#NormalTok("Attaching package: 'lavaan'");],));
]
#block[
#Skylighting(([#NormalTok("The following object is masked from 'package:psych':");],
[],
[#NormalTok("    cor2cov");],));
]
]
Some packages provide messages about dependencies or masking of functions that have the same name as functions in other packages.

Once a package is loaded in a session, various package functions can be called as needed. We describe functions and arguments in some detail in the following chapters.

== Data Files
<data-files>
Next, you will need to develop skills about getting your data in order for your analysis. R is quite flexible when it comes to reading data files. Here we illustrate various methods for reading those files.

=== SPSS files
<spss-files>
SPSS is popular in social science research so it is likely you will need to load an SPSS file at some point. R does not read SPSS files natively, so to use an SPSS file you have to first load a 'helper' package. There are a few of these packages available, here we will use the #emph[Hmisc] package. It is loaded using the #emph[library] function we discussed above. Note that we only need the #emph[Hmisc] package for SPSS files; the other illustrated file formats can be read by base R file functions. Also note that the package can read SAS and Stata data files. Details about using the package can be found at #link("https://cran.r-project.org/web/packages/Hmisc/index.html").

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(Hmisc)");],));
#block[
#Skylighting(([],
[#NormalTok("Attaching package: 'Hmisc'");],));
]
#block[
#Skylighting(([#NormalTok("The following object is masked from 'package:psych':");],
[],
[#NormalTok("    describe");],));
]
#block[
#Skylighting(([#NormalTok("The following objects are masked from 'package:base':");],
[],
[#NormalTok("    format.pval, units");],));
]
]
The #emph[Hmisc] package has the #emph[spss.get] function we use to read the file. In this example, we use two arguments --- #strong[file = “ESSP17forRnoMiss.sav] to designate the file and #strong[use.value.labels = FALSE] to suppress adding value labels to the file. The #strong[spss.file] is an object we create using the #strong[\<-] assignment operator. This object is the data file we can use in subsequent analyses.

The #strong[head(spss.file)] function (it is an R function) and argument lists the first few records of our #strong[spss.file] object.

#block[
#Skylighting(([#NormalTok("spss.file ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("spss.get");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"ESSP17forRnoMiss.sav\"");#NormalTok(", ");],
[#NormalTok("                      ");#AttributeTok("use.value.labels =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(spss.file)");],));
#block[
#Skylighting(([#NormalTok("  SchCode C1 C2 C3 C4 C5 C6 C7 C17 C18 C19 C20 C21 C22 Gender");],
[#NormalTok("1       6  1  1  1  1  1  1  1   1   1   1   1   1   1      1");],
[#NormalTok("2       5  2  2  3  1  2  3  2   2   1   2   2   1   2      1");],
[#NormalTok("3       8  2  4  1  1  2  2  2   1   1   3   2   1   4      1");],
[#NormalTok("4      12  2  4  4  2  4  4  2   4   1   4   2   4   2      0");],
[#NormalTok("5      13  1  2  3  4  2  3  3   3   1   1   1   1   4      1");],
[#NormalTok("6      12  4  3  3  4  1  2  3   3   1   2   3   4   3      1");],));
]
]
=== Comma separated value (.csv) format files
<comma-separated-value-.csv-format-files>
Comma separated data files are popular in the R world. They have some nice characteristics:

- Format: Plain text, easy to read in any text editor.
- Content: Just data, separated by commas (or other delimiters like tabs).
- Features: No formatting, formulas, multiple sheets, or graphs.
- Use Case: Importing/exporting data between different programs, large datasets.

The following syntax will read a .csv file. The #strong[read.csv] function is a part of base R so there is no need for a 'helper' package. Again, the #strong[file = "ESSP17forRnoMiss.csv"] argument designates the file name, #strong[the header = TRUE] argument indicates there is a header row with variable names, and the #strong[sep = ","] argument indicates that columns are separated by commas (other characters can be used to separate columns, commas are popular ergo the name). The #strong[head(csv.file)] function lists the first few records of our #strong[csv.file] object.

#block[
#Skylighting(([#NormalTok("csv.file ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"ESSP17forRnoMiss.csv\"");#NormalTok(", ");],
[#NormalTok("                     ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                     ");#AttributeTok("sep =");#NormalTok(" ");#StringTok("\",\"");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(csv.file)");],));
#block[
#Skylighting(([#NormalTok("  SchCode C1 C2 C3 C4 C5 C6 C7 C17 C18 C19 C20 C21 C22 Gender");],
[#NormalTok("1       6  1  1  1  1  1  1  1   1   1   1   1   1   1      1");],
[#NormalTok("2       5  2  2  3  1  2  3  2   2   1   2   2   1   2      1");],
[#NormalTok("3       8  2  4  1  1  2  2  2   1   1   3   2   1   4      1");],
[#NormalTok("4      12  2  4  4  2  4  4  2   4   1   4   2   4   2      0");],
[#NormalTok("5      13  1  2  3  4  2  3  3   3   1   1   1   1   4      1");],
[#NormalTok("6      12  4  3  3  4  1  2  3   3   1   2   3   4   3      1");],));
]
]
=== Text (.dat) format files (aka tab-delimited)
<text-.dat-format-files-aka-tab-delimited>
Another popular file format is the .dat format. It is a flexible format that can contain diverse types of data. The read.delim() function in R is a base R function used to import data from delimited text files, particularly those that are tab-separated. It is a wrapper around the more general read.table() function, with default settings optimized for tab-delimited files.

Key Features and Usage:

- Tab Delimited Files: By default, read.delim() assumes your data fields are separated by tabs (.
- Header: It defaults to header = TRUE, meaning it expects the first row of your file to contain the column names.
- Decimal Separator: It defaults to using a period (.) as the decimal point for numbers. If your file uses a comma (,) as the decimal separator, you would use read.delim2() instead.
- Data Frame Output: The imported data is returned as an R data frame.

The arguments are the same as those used in the .csv example. The #strong[head(csv.file)] function lists the first few records of our #strong[dat.file] object.

#block[
#Skylighting(([#NormalTok("dat.file ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.delim");#NormalTok("(");#StringTok("\"ESSP17forRnoMiss.dat\"");#NormalTok(", ");],
[#NormalTok("                       ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(dat.file)");],));
#block[
#Skylighting(([#NormalTok("  SchCode C1 C2 C3 C4 C5 C6 C7 C17 C18 C19 C20 C21 C22 Gender");],
[#NormalTok("1       6  1  1  1  1  1  1  1   1   1   1   1   1   1      1");],
[#NormalTok("2       5  2  2  3  1  2  3  2   2   1   2   2   1   2      1");],
[#NormalTok("3       8  2  4  1  1  2  2  2   1   1   3   2   1   4      1");],
[#NormalTok("4      12  2  4  4  2  4  4  2   4   1   4   2   4   2      0");],
[#NormalTok("5      13  1  2  3  4  2  3  3   3   1   1   1   1   4      1");],
[#NormalTok("6      12  4  3  3  4  1  2  3   3   1   2   3   4   3      1");],));
]
]
=== Text (.dat) format files without variable names (header = FALSE)
<text-.dat-format-files-without-variable-names-header-false>
Those of you using MPlus will be familiar with tab-delimited data files that do not have names in the the header. If you use these files in R, you will have to attach names to variables (like you have to in MPlus). The following code does just that. First we read the file as usual. Next, we use the R #strong[colnames] function to do the renaming per the names specified in the #strong[C()] (concatentaion) function. As usual, we check our work with the #strong[head(dat2.file)] function and argument.

#block[
#Skylighting(([#NormalTok("dat2.file ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.delim");#NormalTok("(");#StringTok("\"ESSP17forRnoMiss2.dat\"");#NormalTok(", ");],
[#NormalTok("                       ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("colnames");#NormalTok("(dat2.file) ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"SchCode\"");#NormalTok(", ");#StringTok("\"C1\"");#NormalTok(", ");#StringTok("\"C2\"");#NormalTok(", ");#StringTok("\"C3\"");#NormalTok(", ");#StringTok("\"C4\"");#NormalTok(", ");#StringTok("\"C5\"");#NormalTok(", ");#StringTok("\"C6\"");#NormalTok(", ");#StringTok("\"C7\"");#NormalTok(",");],
[#NormalTok("                          ");#StringTok("\"c17\"");#NormalTok(", ");#StringTok("\"C18\"");#NormalTok(", ");#StringTok("\"C19\"");#NormalTok(", ");#StringTok("\"C20\"");#NormalTok(", ");#StringTok("\"C21\"");#NormalTok(", ");#StringTok("\"C22\"");#NormalTok(", ");#StringTok("\"Gender\"");#NormalTok(") ");],
[#FunctionTok("head");#NormalTok("(dat2.file)  ");],));
#block[
#Skylighting(([#NormalTok("  SchCode C1 C2 C3 C4 C5 C6 C7 c17 C18 C19 C20 C21 C22 Gender");],
[#NormalTok("1       6  1  1  1  1  1  1  1   1   1   1   1   1   1      1");],
[#NormalTok("2       5  2  2  3  1  2  3  2   2   1   2   2   1   2      1");],
[#NormalTok("3       8  2  4  1  1  2  2  2   1   1   3   2   1   4      1");],
[#NormalTok("4      12  2  4  4  2  4  4  2   4   1   4   2   4   2      0");],
[#NormalTok("5      13  1  2  3  4  2  3  3   3   1   1   1   1   4      1");],
[#NormalTok("6      12  4  3  3  4  1  2  3   3   1   2   3   4   3      1");],));
]
]
== Subsetting Data Files
<subsetting-data-files>
In measurement work, we are often interested in looking at sets of measures embedded in a larger data files. It is not uncommon to have a file containing 5 or 6 (or 7 or 10) sets of items that form scales of interest. Given this situation, we need to pull one or more of those item sets out of the larger data set. R provides for some flexible ways of doing that.

=== Option 1 - Select variables by columns
<option-1---select-variables-by-columns>
Let's say we are interested in a scale composed of items C1 - C7. These items are contiguous in the data file. First, we create an object we call #strong[data] from our #strong[read.csv] function (reading the .csv file). Next, we create a new object #strong[scale] using the #strong[\(data\[,2:8\])] command. This command says select columns 2 - 8 from the #strong[data] object and assign those columns to the #strong[scale] object. Our #strong[head(scale)] function will tell us if we are successful. We are.

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#StringTok("\"ESSP17forRnoMiss.csv\"");#NormalTok(", ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#NormalTok("scale ");#OtherTok("<-");#NormalTok(" (data[,");#DecValTok("2");#SpecialCharTok(":");#DecValTok("8");#NormalTok("])");],
[#FunctionTok("head");#NormalTok("(scale)");],));
#block[
#Skylighting(([#NormalTok("  C1 C2 C3 C4 C5 C6 C7");],
[#NormalTok("1  1  1  1  1  1  1  1");],
[#NormalTok("2  2  2  3  1  2  3  2");],
[#NormalTok("3  2  4  1  1  2  2  2");],
[#NormalTok("4  2  4  4  2  4  4  2");],
[#NormalTok("5  1  2  3  4  2  3  3");],
[#NormalTok("6  4  3  3  4  1  2  3");],));
]
]
=== Option 2 - Select variables by column position
<option-2---select-variables-by-column-position>
In this example, we will select variables that are not contiguous in the data file. Say we are interested in a scale composed of items C2 - C4 and C19 - C21. We use the same logic discussed above the only difference being is that we have to specify the actual columns in the #strong[c()] function. We use the #strong[head(scale2)] function to see if we are successful. Again, we are.

#block[
#Skylighting(([#NormalTok("scale2 ");#OtherTok("<-");#NormalTok(" (data[");#FunctionTok("c");#NormalTok("(");#DecValTok("3");#NormalTok(",");#DecValTok("4");#NormalTok(",");#DecValTok("5");#NormalTok(",");#DecValTok("11");#NormalTok(",");#DecValTok("12");#NormalTok(",");#DecValTok("13");#NormalTok(")])");],
[#FunctionTok("head");#NormalTok("(scale2)");],));
#block[
#Skylighting(([#NormalTok("  C2 C3 C4 C19 C20 C21");],
[#NormalTok("1  1  1  1   1   1   1");],
[#NormalTok("2  2  3  1   2   2   1");],
[#NormalTok("3  4  1  1   3   2   1");],
[#NormalTok("4  4  4  2   4   2   4");],
[#NormalTok("5  2  3  4   1   1   1");],
[#NormalTok("6  3  3  4   2   3   4");],));
]
]
=== Option 3 - Select variables by variable name
<option-3---select-variables-by-variable-name>
In this example, again we will select variables that are not contiguous in the data file. Say we are interested in a scale composed of items C1, C3, C7, C19, and C21. We use the same logic discussed above the only difference being is that we use actual columns names in the #strong[c()] function. We use the #strong[head(scale3)] function to see if we are successful. Yep, we are.

#block[
#Skylighting(([#NormalTok("scale3 ");#OtherTok("<-");#NormalTok(" (data[,");#FunctionTok("c");#NormalTok("(");#StringTok("\"C1\"");#NormalTok(", ");#StringTok("\"C3\"");#NormalTok(", ");#StringTok("\"C7\"");#NormalTok(", ");#StringTok("\"C19\"");#NormalTok(", ");#StringTok("\"C21\"");#NormalTok(")])");],
[#FunctionTok("head");#NormalTok("(scale3)");],));
#block[
#Skylighting(([#NormalTok("  C1 C3 C7 C19 C21");],
[#NormalTok("1  1  1  1   1   1");],
[#NormalTok("2  2  3  2   2   1");],
[#NormalTok("3  2  1  2   3   1");],
[#NormalTok("4  2  4  2   4   4");],
[#NormalTok("5  1  3  3   1   1");],
[#NormalTok("6  4  3  3   2   4");],));
]
]
== Final Thoughts
<final-thoughts>
One of the things you will discover as you work with R is that some of the things GUI oriented programs like SPSS and Stata do for you will not necessarily happen in R. Often you have to do some tasks yourself. Like any new skill, the more you practice with R and RStudio, the more proficient you will become.

For a fairly accessible resource for using R, the book #emph[R for Data Science (2nd edition)] @wickham_2023 is highly recommended. It is completely free to read online #link("https://r4ds.hadley.nz/"), teaches modern tidyverse tools, and focuses on practical skills like data import, cleaning, and visualization. For those of you who are more adventuresome, you can download code and files for the book and compile a copy on your own computer. The link for the book code and files is #link("https://github.com/hadley/r4ds/").

== References
<references-1>
= Constructs, Literature Reveiw, and Item Generation
<constructs-literature-reveiw-and-item-generation>
== Defining the Construct
<defining-the-construct>
One of the most difficult tasks in scale development is generating a clear and concise definition of the construct to be measured. First, let's consider examples of reasons researchers may find themselves engaging in scale development.

+ The construct the researcher is interested in has not been studied, so no scale exists.
+ A scale exists but not for the population or setting the researcher is interested in.
+ A scale exists for research but it is not appropriate for practice, or vice versa.
+ A scale exists but it is not consistent with the researcher's definition or theory for the construct.
+ A scale exists but it performs poorly.
+ The researcher wants to create a competing scale for an existing scale.
+ A scale exists but its purpose is not compatible with the purpose of the researcher.
+ The researchers want to combine items in a secondary dataset and determine if it is defensible to treat them as a construct.

Each of these examples requires a different set of validation tasks. Some may start at the beginning of the sequence we present, some start part way through the process, and some may skip or repeat steps.

In reality, researchers have some level of expertise and knowledge of the topic area and the constructs they are interested in. To the extent that they have been studying a a research topic and have identified a measurement gap, they already have some level of familiarity with the literature and the construct of interest. Despite that head start, however, it can still be difficult to define a construct adequately.

At this early stage of specifying a definition, researchers should clearly articulate the population, setting, and purpose of their future scale. In other words, starting the scale development process requires thinking hard about the #strong[#emph[ending]] of the scale development process: who will respond to the scale, what will scores mean across the range of possible scores, and what decisions will be made based on the scores obtained?

A good construct definition provides enough specificity to convey its major unique and distinguishing characteristics and it major facets or dimensions. The definition is specific enough to imply the nature of questions that will be used to measure it. Of course, these characteristics of any definition are open to interpretation, but they are useful. A well-defined construct lays the foundation for a rigorous, systematic validation process.

Here is an example from the literature. In a 2024 study, #cite(<yamazumi_2026>, form: "prose") developed and validated a scale called the Decent Work Scale for Nurses (DWS-N). They specificed the scale was for hospital nurses (population and setting). The authors discuss two existing decent work scales and note they are for general working populations, not the specific conditions under which nurses work. In addition, they do not adequately capture how nurses experience those conditions. They also support their definition with theory. The general purpose of the scale is to understand how nurses experience their work conditions and identify ways to improve those conditions. In their first mention of the construct, they describe decent work as: “the experiential realization of structural labour conditions” (p.1). This description does not lend itself well to features of a good construct definition above! However, the authors later provide a more specific definition of decent work:

#quote(block: true)[
. . . a state in which workers' rights are protected, individuals receive equal treatment in an appropriate working environment, and opportunities for self-actualization are achieved through fulfilling work (p.3)
]

In conjunction with information on the intended population, setting, and purpose, the definition conveys the major facets of the construct and hints at the potential topics of items. For example, we would expect the scale to be specific to the work settings of nurses, and to include items related both to actual “structural labour conditions” and how those conditions are experienced by nurses.

Here is an example of a construct definition from a another study:

#quote(block: true)[
Self-compassion, therefore, entails three basic components: 1) extending kindness and understanding to oneself rather than harsh self-criticism and judgment; 2) seeing one's experiences as part of the larger human experience rather than as separating and isolating; and 3) holding one's painful thoughts and feelings in balanced awareness rather than over-identifying with them.” @neff_2003[p.~224]
]

The authors do not specify the intended respondents of the scale but describe focus groups with undergraduate students to explore their perceptions and experiences with self-compassion, suggesting both the intended population and setting. The authors indicate the purpose is to study “psychological outcomes associated with different levels of self-compassion.” (p.~226)

This definition conveys major facets of their conceptualization of self-compassion and implies that the scale will include questions reflecting each. The purpose given for the scale suggests their primary goal is to obtain scores to use in research to understand self-compassion and its role in mental health.

=== Fairness of Scales and the Use of Scores
<fairness-of-scales-and-the-use-of-scores>
Authors of the first construct definition above specified a practice application as the ultimate purpose of scores from their scale: to improve work conditions for nursing. The more specific definition about workers' rights, equal treatment, and self-actualization implies the researchers' concern with social justice in nursing settings. The purpose of the future scores from the scale is consistent with the Standards for Educational and Psychological testing @aera_2014, which devotes a chapter to defining fairness in testing and presenting 20 standards for fairness.

#quote(block: true)[
Fairness is a fundamental validity issue and requires attention throughout all stages of test development and use. . . . fairness to all individual in the intended population of test-takers is an overriding, foundational concern @aera_2014[p.~49].
]

The authors discuss facets of fairness that apply to steps in the scale development process, including accessibility related to language and disability; fairness during testing; lack of statistical biase in scores and comparability in the meaning of test scores across different groups (we will discuss this topic as measurement invariance and differential functioning of items and scales). These and other aspects of fairness during scale development are all designed to ensure fairness in the use of scores for their intended purpose.

The articulated purpose of the second study was to study the phenomenon of self-compassion and its relationship to mental health. Although the authors do not specify the utility of gaining this knowledge, understanding the three theory-based components of self-compassion would likely have future implications for mental health therapy for undergraduate students.

== The Literature Review
<the-literature-review>
== Item Generation
<item-generation>
= Classical Test Theory
<classical-test-theory-1>
== Introduction
<introduction-2>
Classical test theory (CTT) has a long history as a primary framework for developing and evaluating educational and psychological tests and scales @devillis_2006@crocker_algina_1986 and in social work measurement @unick_stone_2010. Although it has lost ground to more modern approaches to measurement assessment (e.g., Item Response Theory), it still has relevance to many measurement tasks. CTT should be in the toolbox of every measurement researcher.

== Classical Test Theory Overview
<classical-test-theory-overview>
CTT is a theory about test scores based on the basic assumption that a person's observed score on a test or scale is determined by a true score and random error. The equation expressing this relationship is $ O = T + E $ where $O$ is the individual's observed score, $T$ is the true score, and $E$ is the error term @allen_yen_2002. The true score and error terms in the equation are theoretical constructs -- they are not directly observable but are assumed to influence a person's observes score. The true score term is defined as the mean of a distribution of scores obtained by repeated independent testing of an individual using the same test or, alternatively, as the expected score over responses to a set of parallel tests. The error term consists of random fluctuations in the independent testing situations. It is defined as the difference between the observed score and its theoretical true score. Thus, the error score is ‘that part of the obtained score which is unsystematic, random, due to chance. It is the accumulated effects of all uncontrolled and unspecified influencing factors included in the test score' @allen_yen_2002. In application, a respondent's observed score, which is usually a summed score, is an estimate of that respondent's true score plus an error term. A smaller error term gives rise to a more precise true score estimate.

A number of important item and scale characteristics were derived from this equation @allen_yen_2002. Foremost among these were the concepts of reliability and the standard error of measurement (SEM). In everyday terms, a reliable instrument is one that performs in a consistent and predictable way. There are several types of reliability. For example, test-retest reliability is concerned with the extent to which an instrument produces consistent scores from one administration to another. This type of reliability is referred to as the temporal stability of an instrument. If true parallel forms of an instrument are constructed, the correlation between the administrations of the two forms to the same group of people produces an alternate-forms reliability coefficient. If it is not feasible to create two strictly parallel forms of an instrument, it may be possible to split an instrument into two sets of items and compute a correlation between responses to those sets. This type of reliability is called split-half reliability.

Another popular measure of reliability is called Cronbach's coefficient alpha. Coefficient alpha is a measure of the extent to which a set of items measure something in common as indicated by high correlations between items. While there are various definitions of coefficient alpha, the best way to think about it is that it is an index how much of the proportion of total variance in a set of items is due to true score variance. If a scale is perfectly reliable from an internal consistency standpoint, all of the variance in the set of items is due to true score variance. Thus, coefficient alpha is numerically expressed as the proportion of the observed score variance accounted for by true score variance and has a value that will fall between 0 and 1.0.

Finally, the standard error of measurement is defined as the standard deviation of the error term. It is a measure of the variability of theoretical errors over a large number of instrument administrations expressed in standard deviation units. Smaller SEM coefficients are desirable since the smaller the SEM, the smaller the effect that errors of measurement have on estimated true scores. When the SEM of a scale is zero, observed scores and true scores are equivalent. Importantly, a scale's reliability and its SEM are inversely related with a higher scale reliability coefficient giving rise to a smaller SEM value. Finally, an SEM coefficient is useful for constructing confidence intervals for true scores estimates @allen_yen_2002.

== The Test
<the-test>
This vignette describes a CTT analysis of a test designed to measure social work doctoral student's knowledge of statistics. It is an actual test used at the OSU College of Social Work some years ago. It was designed to determine what kind of statistical instruction was needed for incoming doctoral students. The test contained 25 true-false items, 45 multiple choice items, and a set of five applied problems. In this analysis, we will focus on 20 of the multiple choice items.

== Load Packages and Data File
<load-packages-and-data-file>
We use the #emph[CTT] package @willse_2018 and #emph[schoolmath] package @schoolmath_2023 for the analysis. An accessible overview of the #emph[CTT] package is provided by #cite(<sheng_2019>, form: "prose"). We use the #emph[library] function to load the packages for our analysis session.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(CTT)");],
[#FunctionTok("library");#NormalTok("(schoolmath)");],));
]
The data file is in a comma separated values (.csv) format and is loaded with the #strong[read.csv] function. The #strong[file = "exam\_m\_c.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that it is a comma delimited file.

The test items are in the last twenty columns of the file so we select those columns with the second command #strong[mcdata\[,2:21\]] and assign them to an object called #strong[statsdata]. We use the #strong[head(statsdata)] to make sure we have the correct data.

#block[
#Skylighting(([#NormalTok("mcdata ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"exam_m_c.csv\"");#NormalTok(", ");],
[#NormalTok("                   ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                   ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#NormalTok("statsdata ");#OtherTok("<-");#NormalTok(" (mcdata[,");#DecValTok("2");#SpecialCharTok(":");#DecValTok("21");#NormalTok("])");],
[#FunctionTok("head");#NormalTok("(statsdata)");],));
#block[
#Skylighting(([#NormalTok("  Q.1 Q.2 Q.3 Q.4 Q.5 Q.6 Q.7 Q.8 Q.9 Q.10 Q.11 Q.12 Q.13 Q.14 Q.15 Q.16 Q.17");],
[#NormalTok("1   A   B   B   B   B   C   B   C   B    D    D    C    A    B    A    D    B");],
[#NormalTok("2   C   D   A   D   C   B   D   B   D    A    D    D    A    B    C    C    C");],
[#NormalTok("3   B   D   C   D   A   B   A   C   B    D    B    A    A    D    D    A    B");],
[#NormalTok("4   C   C   D   D   D   A   A   D   D    D    A    B    C    B    D    B    C");],
[#NormalTok("5   A   A   A   D   A   A   D   B   A    C    A    D    C    C    C    C    A");],
[#NormalTok("6   A   A   B   C   C   A   A   A   A    A    B    C    C    C    C    B    D");],
[#NormalTok("  Q.18 Q.19 Q.20");],
[#NormalTok("1    D    A    C");],
[#NormalTok("2    A    D    C");],
[#NormalTok("3    C    B    B");],
[#NormalTok("4    B    C    A");],
[#NormalTok("5    A    A    B");],
[#NormalTok("6    C    D    D");],));
]
]
== Score the Exam
<score-the-exam>
The first step in the analysis is to score the exam. We see from the above output that answers in the file are in the original response options (e.g., A, B, C D). In this step, we need to transform those responses into a correct-incorrect format. We do that as follows. First, we create a #strong[key] object which is a list of correct answers (using the #strong[c()] concatenation function). Next we create a #strong[testscore] object using the #strong[score] function with #strong[items = statsdata], #strong[key = key], #strong[output.scored = TRUE] arguments. The final object #strong[scored] contains the correct-incorrect (0 = incorrect and 1 = correct) scoring that we use in following analysis. The #strong[head(scored)] functions lists the first six records in the recoded file.

#block[
#Skylighting(([#NormalTok("key ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"C\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"B\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"C\"");#NormalTok(",");],
[#NormalTok("         ");#StringTok("\"C\"");#NormalTok(",");#StringTok("\"B\"");#NormalTok(",");#StringTok("\"C\"");#NormalTok(",");#StringTok("\"D\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"A\"");#NormalTok(",");#StringTok("\"B\"");#NormalTok(")");],
[#NormalTok("testscore ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("score");#NormalTok("(");#AttributeTok("items =");#NormalTok(" statsdata, ");],
[#NormalTok("                    ");#AttributeTok("key =");#NormalTok(" key, ");],
[#NormalTok("                    ");#AttributeTok("output.scored =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#NormalTok("scored ");#OtherTok("<-");#NormalTok(" testscore");#SpecialCharTok("$");#NormalTok("scored");],
[#FunctionTok("head");#NormalTok("(scored)");],));
#block[
#Skylighting(([#NormalTok("     Q.1 Q.2 Q.3 Q.4 Q.5 Q.6 Q.7 Q.8 Q.9 Q.10 Q.11 Q.12 Q.13 Q.14 Q.15 Q.16");],
[#NormalTok("[1,]   0   0   0   0   0   0   0   0   0    0    0    0    0    0    0    0");],
[#NormalTok("[2,]   0   0   1   1   0   0   1   1   1    1    0    1    0    0    0    1");],
[#NormalTok("[3,]   0   0   0   1   0   0   0   0   0    0    0    0    0    0    0    0");],
[#NormalTok("[4,]   0   1   0   1   1   1   0   0   1    0    1    0    1    0    0    0");],
[#NormalTok("[5,]   0   0   1   1   0   1   1   1   0    0    1    1    1    1    0    1");],
[#NormalTok("[6,]   0   0   0   0   0   1   0   0   0    1    0    0    1    1    0    0");],
[#NormalTok("     Q.17 Q.18 Q.19 Q.20");],
[#NormalTok("[1,]    0    0    1    0");],
[#NormalTok("[2,]    0    1    0    0");],
[#NormalTok("[3,]    0    0    0    1");],
[#NormalTok("[4,]    0    0    0    0");],
[#NormalTok("[5,]    0    1    1    1");],
[#NormalTok("[6,]    1    0    0    0");],));
]
]
== Conduct An Item Analysis
<conduct-an-item-analysis>
In CTT there are two important item characteristics: difficulty and discrimination @shultz_2021@allen_yen_2002@crocker_algina_1986. Item difficulty refers to the proportion of test-takers who answer a particular item correctly. It is often represented by a "p-value," which ranges from 0 to 1, where 0 means no one answered correctly and 1 means everyone did. A lower p-value indicates a more difficult item. For items with only two possible responses (like ours), the p-value is calculated by dividing the number of correct answers by the total number of test-takers. A difficulty index of 0.5 (50%) is often considered ideal, as it suggests the item is neither too easy nor too difficult for the test-taking population. Items with difficulty indices below 0.2 are generally considered difficult, while those above 0.8 are considered easy. It is important to keep in mind that although it is referred to as item difficulty, it is essentially a measure of how easy the item is. A low p-value (high difficulty) means the item was hard to get right, while a high p-value (low difficulty) means it was easy.

Item discrimination refers to an item's ability to differentiate between individuals with varying levels of the underlying trait being measured by a test. A good item discriminator will tend to be answered correctly by those who score highly on the overall test (high ability) and incorrectly by those who score low on the overall test (low ability). Ideally, an item should be able to distinguish between individuals who possess more or less of the characteristic being measured. For example, on our test test, a good item should be answered correctly by students who understand statistics and incorrectly by those who have \
less of an understanding. Item discrimination is often measured using a correlation coefficient, such as the point-biserial correlation, which compares the performance on an individual item to the overall test score. A positive correlation indicates that the item is working as expected, differentiating between high and low scorers. A negative correlation suggests the item is flawed, with high-scoring individuals performing poorly on it and low-scoring individuals performing well. This is a major red flag, potentially indicating a miskeyed item, poor wording, or that the item is measuring something different from the rest of the test. An item with zero discrimination does not differentiate between individuals and may be measuring something other than the intended construct, or the item may be too easy or too difficult. Items with good discrimination are crucial for a test's overall ability to accurately measure what it is intended to measure and to provide meaningful results.

We do an item analysis using the #strong[itemAnalysis] function in the #emph[CTT] package. There are several arguments available for this function. We use the #strong[items = scored] argument to tell the function which items we are interested in analyzing (all items in this case). The #strong[itemReport = TRUE] argument indicates we want a report. The #strong[hardFlag = .2] and #strong[easyFlag = .8] indicate we want an item with a mean (#emph[p]-value) less than .20 to be flagged as easy item, an item with a mean greater than .80 (#emph[p]-value) to be flagged as a hard item. The #strong[pBisFlag = .2] and #strong[bisFlag = .2] indicate that we want an item flagged as having low discrimination. The #strong[flagStyle = c("X",““)] indicates that items flagged using the above cutoffs are designated with an #strong[X] if flagged, and a blank otherwise. Finally, we ask for the report with the #strong[iA\$itemreport] command.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],
[#NormalTok("iA ");#OtherTok("<-");#FunctionTok("itemAnalysis");#NormalTok("(");#AttributeTok("items =");#NormalTok(" scored, ");#AttributeTok("itemReport =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("hardFlag =");#NormalTok(" .");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("easyFlag =");#NormalTok(" .");#DecValTok("8");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("pBisFlag =");#NormalTok(" .");#DecValTok("2");#NormalTok(",");],
[#NormalTok("                  ");#AttributeTok("bisFlag  =");#NormalTok(" .");#DecValTok("2");#NormalTok(",  ");],
[#NormalTok("                  ");#AttributeTok("flagStyle =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"X\"");#NormalTok(",");#StringTok("\"\"");#NormalTok("))");],
[#NormalTok("iA");#SpecialCharTok("$");#NormalTok("itemReport");],));
#block[
#Skylighting(([#NormalTok("   itemName itemMean  pBis   bis alphaIfDeleted hard easy lowPBis lowBis");],
[#NormalTok("1       Q.1     0.47 0.535 0.672          0.796                         ");],
[#NormalTok("2       Q.2     0.53 0.471 0.591          0.800                         ");],
[#NormalTok("3       Q.3     0.55 0.230 0.289          0.813                         ");],
[#NormalTok("4       Q.4     0.36 0.443 0.568          0.801                         ");],
[#NormalTok("5       Q.5     0.37 0.376 0.481          0.805                         ");],
[#NormalTok("6       Q.6     0.82 0.267 0.390          0.810         X               ");],
[#NormalTok("7       Q.7     0.71 0.466 0.618          0.800                         ");],
[#NormalTok("8       Q.8     0.57 0.363 0.457          0.806                         ");],
[#NormalTok("9       Q.9     0.30 0.295 0.388          0.809                         ");],
[#NormalTok("10     Q.10     0.52 0.278 0.348          0.810                         ");],
[#NormalTok("11     Q.11     0.40 0.511 0.648          0.797                         ");],
[#NormalTok("12     Q.12     0.58 0.527 0.666          0.796                         ");],
[#NormalTok("13     Q.13     0.62 0.264 0.337          0.811                         ");],
[#NormalTok("14     Q.14     0.52 0.518 0.649          0.797                         ");],
[#NormalTok("15     Q.15     0.38 0.252 0.321          0.812                         ");],
[#NormalTok("16     Q.16     0.32 0.170 0.222          0.816                 X       ");],
[#NormalTok("17     Q.17     0.41 0.465 0.588          0.800                         ");],
[#NormalTok("18     Q.18     0.32 0.394 0.514          0.804                         ");],
[#NormalTok("19     Q.19     0.33 0.340 0.442          0.807                         ");],
[#NormalTok("20     Q.20     0.40 0.415 0.526          0.803                         ");],));
]
]
We can interpret the item analysis as follows. The #strong[itemMean] column presents the proportion of students who got the item correct (it is the p-value). The 'hard' and 'easy' columns show the flag values we set in the function arguments using the 'X' symbol. We see that only one item (Q.6) was flagged (itemMean = .82) as too easy.

The #strong[pBis] column presents values for the point-biserial correlation. A few comments about this measure might be helpful. A point-biserial correlation is a statistical measure used to assess the relationship between a dichotomous item and a continuous variable (in our case the total score on the test). It essentially indicates how well an item discriminates between high and low-scoring individuals on the overall test. For example, a positive point-biserial correlation (closer to +1) suggests that students who score high on the overall test are more likely to get the item correct, indicating a good item. A point-biserial correlation near zero suggests that the item doesn't differentiate well between high and low scorers, indicating a weak item. We see that one item (Q.16) was flagged as having a low pBis (pBis = .17).

== Conduct A Distractor Analysis
<conduct-a-distractor-analysis>
A distractor analysis is a process of evaluating how well the incorrect answer options (distractors) in multiple-choice questions function to discriminate between students of different ability levels. It helps assess whether distractors are effectively attracting students who have a weaker understanding of the material while being avoided by those with a stronger grasp. Here is a more detailed explanation:

- A distractor is an incorrect answer option in a multiple-choice question. Ideally, distractors should be plausible and appealing to students who are struggling with the material, but not to those who understand it well.
- The purpose of distractor analysis is to identify poorly functioning distractor. Distractors that are frequently chosen by high-scoring students or not chosen at all by anyone are considered ineffective and should be revised or removed.
- By analyzing distractor performance, test developers can refine the wording and content of distractors to make them more effective in differentiating between ability levels.
- If a distractor is consistently chosen by a particular group of students, it may indicate a common misconception about the topic.
- By ensuring that distractors are functioning as intended, distractor analysis contributes to the overall quality and fairness of the test.

A distractor analysis typically involves calculating the proportion of students at different ability levels (e.g., based on total test scores) who choose each distractor. The results are then examined to see if the distractors are performing as expected, with higher proportions of low-scoring students selecting them compared to high-scoring students.

#block[
#Skylighting(([#NormalTok("da ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("distractorAnalysis");#NormalTok("(statsdata, ");],
[#NormalTok("                         key, ");],
[#NormalTok("                         ");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],));
]
Let's look at a reasonably 'good' question through a distractor analysis lens. Q.3 is presented as follows:

#emph[Which of the following is the least influenced by outliers?]

- #emph[A. Median]
- #emph[B. Mean]
- #emph[C. Variance]
- #emph[D. Standard deviation]

Q.3 output from our distractor analysis is:

#block[
#Skylighting(([#NormalTok("da");#SpecialCharTok("$");#NormalTok("Q");#FloatTok(".3");],));
#block[
#Skylighting(([#NormalTok("  correct key  n rspP   pbis discrim lower mid50 mid75 upper");],
[#NormalTok("A       *   A 55 0.55  0.230   0.409 0.433 0.462  0.56 0.842");],
[#NormalTok("B           B 17 0.17 -0.291  -0.214 0.267 0.154  0.16 0.053");],
[#NormalTok("C           C 12 0.12 -0.131  -0.081 0.133 0.038  0.24 0.053");],
[#NormalTok("D           D 16 0.16 -0.257  -0.114 0.167 0.346  0.04 0.053");],));
]
]
First, we see that just over half of the students (resP = .55) got the correct answer (A). The "pbis" column presents a key statistic used to evaluate the effectiveness of each answer option, including the correct answer and the incorrect options (distractors). It measures the relationship between performance on a specific response option and overall test performance. A good distractor analysis will show that the correct answer has a positive pbis (meaning high-scoring students tend to choose it), while distractors have negative or near-zero or negative pbis values (meaning high-scoring students are less likely to choose them). Pbis Values \> .20 suggests that students who perform well on the overall test are more likely to select the correct answer. Our obtained value of .23 indicates this is the case for our students.

The "discrim" column refers to the discrimination index for each distractor (this index is also called the D index). This value indicates how well a particular distractor differentiates between students who perform well on the overall test (high ability) and those who perform poorly (low ability). In effect, it is a measure of the effectiveness of a distractor. Ideally, a good distractor should be more appealing to students with lower overall test scores (lower ability) than to students with higher scores (higher ability).

The discrimination index is typically calculated by comparing the proportion of students in the high-scoring group (e.g., top 25%) who chose that distractor with the proportion of students in the low-scoring group (e.g., bottom 25%) who chose the same distractor. Negative Values indicate that the distractor is functioning as intended, attracting more low-performing students than high-performing students. The closer the value is to -1, the more effective the distractor is at distinguishing between the two groups. Values Near zero suggest that the distractor is not effectively discriminating between high and low performers, meaning it's equally likely to be chosen by both groups. It may be too easy to rule out or simply not plausible. Positive Values may signal a problematic distractor, where high-performing students are selecting it more often than low-performing students. This could indicate a flaw in the item or that the distractor is, in fact, arguably correct. A strong negative discrimination value for a distractor indicates that it's functioning effectively, while a near-zero or positive value suggests that the distractor might need revision or removal. Our distractor D values (B = -.29, C = -.08, D = -.11) indicate they are working as designed for this question.

Now let's take a look at a question that might need some revision. The question is (Q.16):

#emph[If you wanted to measure the association between gender (2-level categorical) and scores on an eating disorder risk scale (continuous), you would use:]

- #emph[A. Spearman's rho]
- #emph[B. A dependent samples t-test]
- #emph[C. An independent samples t-test]
- #emph[D. Chi-square]

#block[
#Skylighting(([#NormalTok("da");#SpecialCharTok("$");#NormalTok("Q");#FloatTok(".16");],));
#block[
#Skylighting(([#NormalTok("  correct key  n rspP   pbis discrim lower mid50 mid75 upper");],
[#NormalTok("A           A 26 0.26 -0.228  -0.156 0.367 0.154  0.28 0.211");],
[#NormalTok("B           B 25 0.25 -0.121   0.030 0.233 0.346  0.16 0.263");],
[#NormalTok("C       *   C 32 0.32  0.170   0.254 0.167 0.269  0.48 0.421");],
[#NormalTok("D           D 17 0.17 -0.229  -0.128 0.233 0.231  0.08 0.105");],));
]
]
We see that about one-third of the students (resP = .32) got the correct answer (C). The pbis value (= .17) indicates that students who perform well on the test are not necessarily more likely to select the correct answer (recall that a value \>= .20 is desirable). Our distractor D values (A = -.16, B = .03, D = -.13) indicate they are not working as designed for this question. The positive discrim value for distractor B suggests that this is a confusing option for students.

Finally, let's examine the question that was flagged as too easy (Q.6). The question is:

#emph[Which of the following is an important value in analyzing data?]

- #emph[A. Always looking for practical implications of results]
- #emph[B. Wanting to prove a point]
- #emph[C. Needing to find complicated solutions]
- #emph[D. Focusing on statistical significance]

#block[
#Skylighting(([#NormalTok("da");#SpecialCharTok("$");#NormalTok("Q");#FloatTok(".6");],));
#block[
#Skylighting(([#NormalTok("  correct key  n rspP   pbis discrim lower mid50 mid75 upper");],
[#NormalTok("A       *   A 82 0.82  0.267   0.333 0.667 0.692     1     1");],
[#NormalTok("B           B  9 0.09 -0.264  -0.133 0.133 0.192     0     0");],
[#NormalTok("C           C  7 0.07 -0.257  -0.133 0.133 0.115     0     0");],
[#NormalTok("D           D  2 0.02 -0.188  -0.067 0.067 0.000     0     0");],));
]
]
In this output we see that over 80% (rspP = .82) of the students got this item correct. All students in the mid75 and upper categories of the total score got it correct. None of the students in the mid75 and upper categories got it correct. The pbis value (= .27) was acceptable indicating that students who performed well on the test were likely to get the item correct.

== Assess Reliability
<assess-reliability>
The concept of reliability is a cornerstone of CTT. In fact, CTT was developed to understand and improve the reliability of psychological tests @devillis_2006. CTT's foundational equation, O = T + E (Observed Score = True Score + Error), directly addresses the concept of reliability by aiming to minimize the error (E) component to get closer to the true score (T). A test is considered reliable if it consistently measures a construct across different administrations or forms of a test. Within the CTT framework, various methods are used to estimate reliability, including:

- Test-retest reliability: Administering the same test to a group at two different times and correlating the scores.
- Internal consistency reliability: Examining the consistency of results across items within a single test, using measures like Cronbach's coefficient alpha.

In this section, we estimate two forms of internal consistency reliability: split-half reliability and coefficient alpha. Split-half reliability assesses how consistently different parts of a test measure the same construct, indicating the degree to which items on a test are measuring the same underlying concept. The method involves dividing a test into two halves (e.g., odd-numbered vs.~even-numbered items) and correlating the scores on those halves. A high correlation between the two halves indicates that the test has high internal consistency, meaning the different parts of the test are measuring the same construct consistently.

=== Split-half reliability
<split-half-reliability>
First, we compute a split-half reliability coefficient with the following code. The #strong[subtest1 \<- scored\[,is.odd(1:20)\]] and #strong[subtest2 \<- scored\[,is.even(1:20)\]] codes splits the items into two sets of scores. The #strong[subscore1 \<- apply(subtest1,1,sum)] and #strong[subscore2 \<- apply(subtest2,1,sum)] codes creates a sum score for each set of scores. The #strong[cor(subscore1, subscore2)] correlates the two subscores and puts them in the #strong[corr] object. We then display that object.

#block[
#Skylighting(([#NormalTok("subtest1 ");#OtherTok("<-");#NormalTok(" scored[,");#FunctionTok("is.odd");#NormalTok("(");#DecValTok("1");#SpecialCharTok(":");#DecValTok("20");#NormalTok(")]");],
[#NormalTok("subtest2 ");#OtherTok("<-");#NormalTok(" scored[,");#FunctionTok("is.even");#NormalTok("(");#DecValTok("1");#SpecialCharTok(":");#DecValTok("20");#NormalTok(")]");],
[#NormalTok("subscore1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("apply");#NormalTok("(subtest1,");#DecValTok("1");#NormalTok(",sum)");],
[#NormalTok("subscore2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("apply");#NormalTok("(subtest2,");#DecValTok("1");#NormalTok(",sum)");],
[#NormalTok("corr ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cor");#NormalTok("(subscore1, subscore2)");],
[#NormalTok("corr");],));
#block[
#Skylighting(([#NormalTok("[1] 0.725");],));
]
]
This correlation (= .725) between our split halves is the split-half reliability coefficient. As noted, it is a measure the internal consistency of the test by dividing it into two halves and correlating the scores obtained on those halves. A high correlation indicates that the two halves are measuring the same construct, suggesting good internal consistency and overall reliability. Given a cutoff of \>= .70 for an acceptable reliability coefficient, we would consider our test to be sufficiently reliable.

We should be cautious reporting this version of the reliability coefficient, however, because it is based on a test of reduced length (10 items). Instead, we should report the reliability coefficient computed using the Spearman-Brown formula @sheng_2019. This formula is used to estimate the reliability of a test after changing its length, particularly when dealing with split-half reliability. It adjusts the correlation coefficient obtained from a split-half test to estimate the reliability of the full test, accounting for the reduced length of the split halves.

We can use the #emph[spearman.brown] function to make an adjustment to the original split-half reliability estimate. The arguments for the function are shown below: the #strong[r.xx = corr] argument indicates the function should use the #strong[corr] estimate computed above, the #strong[input = 2] indicates the test length should be doubled, and the #strong[n.or.r ="n"] argument asks function to display the Spearman-Brown version of the reliability estimate.

#block[
#Skylighting(([#FunctionTok("spearman.brown");#NormalTok("(");#AttributeTok("r.xx =");#NormalTok(" corr,");],
[#NormalTok("               ");#AttributeTok("input =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("               ");#AttributeTok("n.or.r =");#NormalTok(" ");#StringTok("\"n\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("$r.new");],
[#NormalTok("[1] 0.841");],));
]
]
We see that the adjusted reliability coefficient (= . 841) is substantially higher than the original estimate. Again, given a cutoff of \>= .70 for an acceptable reliability coefficient, we would consider our test to be sufficiently reliable.

=== Coefficent aplha
<coefficent-aplha>
Coefficient alpha is a another measure of the extent to which a set of items measures something in common as indicated by high correlations between items. As a reliability measure, it is as an index of how much of the proportion of total variance in a set of items is due to true score variance. If a scale is perfectly reliable (alpha = 1.0) from an internal consistency standpoint, all of the variance in the set of items is due to true score variance. Thus, coefficient alpha is numerically expressed as the proportion of the observed score variance accounted for by true score variance.

Alpha was computed in the #emph[itemAnalysis] function and can be called with the #strong[iA\$alpha] code.

#block[
#Skylighting(([#NormalTok("iA");#SpecialCharTok("$");#NormalTok("alpha");],));
#block[
#Skylighting(([#NormalTok("[1] 0.813");],));
]
]
Our obtained value (= .81) can be interpreted as 81% in of the variance in our test scores is attributable to true score variance and 19% is attributed to measurement error. As noted above, a cutoff value of \>= .70 for a reliability coefficient is considered to be the threshold for acceptable reliability. Thus, from an alpha standpoint, we consider our test to be sufficiently reliable.

== Compute a Standard Error of Measurement and Confidence Intervals
<compute-a-standard-error-of-measurement-and-confidence-intervals>
The Standard Error of Measurement (SEM) indexes the amount of error in a test score. It represents the standard deviation of scores if a person were to take the same test repeatedly, assuming their true ability remains constant. A smaller SEM indicates greater precision in the measurement, suggesting that the observed score is a more accurate reflection of the individual's true ability.

The formula for computing an #emph[SEM] is $S E M_(upright("test")) = s sqrt(1 - r_(x x))$ where s is the standard deviation of the total test score and r#sub[xx] is coefficient alpha. Using this formula, we compute SEM as follows.

#block[
#Skylighting(([#NormalTok("sem ");#OtherTok("<-");#NormalTok(" ");#FloatTok("4.52");#NormalTok(" ");#SpecialCharTok("*");#NormalTok(" ");#FunctionTok("sqrt");#NormalTok("(");#DecValTok("1");#NormalTok(" ");#SpecialCharTok("-");#NormalTok(" .");#DecValTok("81");#NormalTok(")");],
[#NormalTok("sem");],));
#block[
#Skylighting(([#NormalTok("[1] 1.97");],));
]
]
Our obtained SEM value is 1.97. Again, this value quantifies the amount of error in a test score. It tells you, on average, how much a test taker's observed score might fluctuate if they were to take the same test multiple times. A smaller SEM indicates a more precise measurement, while a larger SEM suggests more measurement error. In some ways, it is a smaller is better index that does not have specific cutoffs useful for interpretation.

The better use of the SEM is to use it in the calculation of score confidence intervals (CIs). The confidence interval for a test score, assuming a normal distribution, is calculated using the formula: Observed Score ± (Z-score \* SEM). The Z-score corresponds to the desired confidence level (e.g., 1.96 for 95%).

We compute our confidence intervals as follows. First, we compute a #strong[sumScore] object using #strong[rowSums] function specifying that it use the #strong[scored] data frame. Then we compute a #strong[LowerCI] by subtracting the product of the SEM and the z-value corresponding to the desired 95% confidence interval. Next, we compute an UpperCI using the same logic but adding it to the sumScore rather than subtracting it. Finally, we use the #strong[cbind] function to concatenate The #strong[LowerCI, sumScore, UpperCI] vectors.

#block[
#Skylighting(([#NormalTok("sumScore ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("rowSums");#NormalTok("(scored)");],
[#NormalTok("LowerCI ");#OtherTok("<-");#NormalTok(" sumScore ");#SpecialCharTok("-");#NormalTok(" (");#FloatTok("1.96");#SpecialCharTok("*");#FloatTok("1.97");#NormalTok(")");],
[#NormalTok("UpperCI ");#OtherTok("<-");#NormalTok(" sumScore ");#SpecialCharTok("+");#NormalTok(" (");#FloatTok("1.96");#SpecialCharTok("*");#FloatTok("1.97");#NormalTok(")");],
[#NormalTok("ScoreCI ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cbind");#NormalTok("(LowerCI, sumScore, UpperCI)");],));
]
Using SEM values to compute confidence intervals takes us into the realm of inferential statistics. Recall that inferential methods are used to estimate population parameters based on sample data, allowing researchers to make inferences about a larger group based on a smaller, representative sample. Although our study was not designed to be inferential in nature, for purposes of exposition, we will treat our data as randomly obtained.

A score on our exam represents a measured value obtained from a sample, while a confidence interval provides a range of plausible values in the population. Essentially, a confidence interval indicates how much uncertainty there is around the score, providing a sense of how well it estimates the true population value. The score serves as a point estimate, which is our best guess for the corresponding population parameter. However, this single score does not tell us how much the true population value might vary. It is likely that the true population score (parameter) is slightly different from the sample score.

A confidence interval provides a range of values that are likely to contain the true population parameter. The confidence level (e.g., 95%) represents the probability that the interval will contain the true population parameter if the study were repeated many times. For example, a 95% confidence interval means that if our study was repeated, say 100 times, in 95 of those studies, CIs would contain the true population parameter.

We view the first and last few records of our confidence interval data using the #strong[head] and #strong[tail] functions.

#block[
#Skylighting(([#FunctionTok("head");#NormalTok("(ScoreCI)");],));
#block[
#Skylighting(([#NormalTok("     LowerCI sumScore UpperCI");],
[#NormalTok("[1,]   -2.86        1    4.86");],
[#NormalTok("[2,]    5.14        9   12.86");],
[#NormalTok("[3,]   -1.86        2    5.86");],
[#NormalTok("[4,]    3.14        7   10.86");],
[#NormalTok("[5,]    9.14       13   16.86");],
[#NormalTok("[6,]    1.14        5    8.86");],));
]
#Skylighting(([#FunctionTok("tail");#NormalTok("(ScoreCI)");],));
#block[
#Skylighting(([#NormalTok("       LowerCI sumScore UpperCI");],
[#NormalTok(" [95,]    3.14        7    10.9");],
[#NormalTok(" [96,]    8.14       12    15.9");],
[#NormalTok(" [97,]   11.14       15    18.9");],
[#NormalTok(" [98,]   13.14       17    20.9");],
[#NormalTok(" [99,]    6.14       10    13.9");],
[#NormalTok("[100,]   12.14       16    19.9");],));
]
]
The practical impact of CIs is shown in the above output. For example, CIs for a score value of 13 were LowerCI = 9.14 and UpperCI = 16.86. We can interpret this by saying we can be 95% confident that the true score value in study is between 9.14 and 16.86. Or, More precisely, a 95% confidence interval means that if you were to repeat the study (using the same methodology and sample size) many times, 95% of the calculated confidence intervals would contain the true population score value.

CIs are measure of estimate precision - larger CIS mean less precise estimates. Our CIs are fairly large. There are two ways to reduce confidence intervals through the calculation of the SEM. One way is to improve reliability. Another way is to reduce scale variability. However, once you have your data, you have your data. Plans to improve the reliability and the standard error of measurement are for the next study.

== Summary
<summary>
What follows is a brief summary of our conclusions.

+ These twenty items appear to measure a general construct (latent trait) of knowledge of statistics.
+ Two items were flagged as needing attention. Q.6 was flagged as being too easy. Q.16 was flagged as having a low PBis. These items need to be reviewed and revised.
+ Reliability indexes were similar and acceptable (split-half reliability = .84 and alpha = .81).
+ All-in-all, these items are acceptable (with some minor revisions) as measures of doctoral student knowledge of statistics.

== References
<references-2>
= Exploratory Factor Analysis
<exploratory-factor-analysis>
== Introduction
<introduction-3>
Exploratory factor analysis (EFA) is an indispensable part of a comprehensive social work measurement research toolkit. It has a rich history in a variety of disciplines @devillis_2006 and has substantive practical benefits in social work applications @forrester_2020.

This vignette illustrates how to run and interpret results from an exploratory factor analysis process. We present a step-by-step example of an EFA of two child-report scales from the Elementary School Success Profile (ESSP).

== The EFA Process
<the-efa-process>
EFA is used to evaluate how well sets of items on a questionnaire or rating scale collectively measure a construct that cannot be validly measured with just one item @beavers_2013@costello_2005. EFA is one of the first types of quantitative analysis of respondents' scores on items emerging from the qualitative initial steps of scale development. EFA is based on correlations or shared variance among items. The assumption is that items are correlated because they measure the same phenomenon. EFA results indicate if scores on a set of items can be used to create a sum or mean composite for use in research or practice. It is often used as the first step toward the more flexible and rigorous scale development procedure of confirmatory factor analysis (CFA). From an EFA, researchers can determine how well individual items measure a hypothesized construct and the overall quality of the new factor created in the analysis. If items that measure more than one construct are analyzed together, an EFA can also provide information on convergent and discriminant validity of the scales.

Common uses of EFA include: reducing a large number of correlated variables to a smaller number of variables (factors), testing theory about the nature and structure of constructs, and determining if it is appropriate to calculate observed composite scores from scores on a set of variables. In the scale development process, EFA provides information about the nature of constructs. For example, is academic self-efficacy a unidimensional construct or does it have math and language dimensions?

Unlike most of the statistical analyses we do, EFA really is exploratory, meaning we rely on the analysis to tell us about the relationship of items to factors. We are willing to modify the model based on results. This process is different from strictly evaluating a hypothesis. The EFA process comprises the following steps and decisions.

This example illustrates the following steps in an EFA.

- Step 1: Select variables and know your data
- Step 2: Determine the type correlations to analyze and evaluate adequacy
- Step 3: Choose an appropriate extraction method
- Step 4: Choosing an appropriate rotation method
- Step 5: Specify and run the factor model
- Step 6: Decide how many factors to retain
- Step 7. Rerun the model and choose the final model

== Load Packages and Data File
<load-packages-and-data-file-1>
For this analysis we will use functions from four packages: #emph[psych] @revelle_2025, #emph[corrplot] @corrplot_2024, #emph[polycor] @polycor_2022, and #emph[EFAtools] @EFAtools_2020. We load the packages with the #strong[library] function as follows:

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(psych) ");],
[#FunctionTok("library");#NormalTok(" (corrplot)");],
[#FunctionTok("library");#NormalTok("(polycor)");],
[#FunctionTok("library");#NormalTok("(EFAtools)");],));
]
Next, we read in our data file using the #strong[read.csv] function using the following arguments:

- #strong[ESSP4EFA.csv] is the comma-delimited data file
- #strong[header = TRUE] indicates that the first row of data contains variable names
- The #strong[sep = ","] indicates that the data columns are separated by commas

Finally, the #strong[head(ESSP4EFA)] command shows the first 6 cases of the data file.

#block[
#Skylighting(([#NormalTok("ESSP4EFA ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#StringTok("\"ESSP4EFA.csv\"");#NormalTok(", ");],
[#NormalTok("                     ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                     ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(ESSP4EFA)");],));
#block[
#Skylighting(([#NormalTok("  ID Boyis1 NGH1 NGH2 NGH3 NGH4 NGH5 NGH6 NGH7 TCH17 TCH18 TCH19 TCH20 TCH21");],
[#NormalTok("1  1      1    1    2    4    2    2    4    2     4     4     4     3     4");],
[#NormalTok("2  2      1    4    4    2    4    4    4    4     4     4     4     4     4");],
[#NormalTok("3  3      1    4    2    4    2    2    4    3     4     4     4     4     4");],
[#NormalTok("4  4      1    4    4    4    3    4    3    4     4     4     4     4     4");],
[#NormalTok("5  5      1    3    2    3    2    2    1    4     4     4     4    NA     4");],
[#NormalTok("6  6      1    4    2    4    4    4    2    4     4     4     4     4     4");],
[#NormalTok("  TCH22");],
[#NormalTok("1     4");],
[#NormalTok("2     4");],
[#NormalTok("3     4");],
[#NormalTok("4     4");],
[#NormalTok("5     2");],
[#NormalTok("6     4");],));
]
]
== Step 1: Select Variables and Examine Data
<step-1-select-variables-and-examine-data>
Researchers must have theoretical and/or empirical reasons for expecting selected items to be related to each other and to one or more underlying latent constructs or factors. Items created through the rigorous qualitative procedures describe earlier in the course are good candidates @devillis_2006. Data collected with existing questionnaires that have validity evidence are also good candidates. Items from secondary data originally designed to measure other constructs will need theoretical justification. We will use data from the Elementary School Success Profile (ESSP) to illustrate the EFA process. The ESSP is a social environmental survey for 3rd through 5th graders. The items were developed in a rigorous scale development process. Therefore, the researchers had prior expectations about the results of the analysis. These data provide a real-life example of how EFA results guided modifications.

The first set of questions assesses students' perceptions of adults in their neighborhood:

- NGH1. Adults who live near me are nice to me.
- NGH2. When I am sad, worried, or upset, I can talk to adults who live near me.
- NGH3. Adults who live near me wave or say hello to me.
- NGH4. If I did something wrong, adults who live near me would say something to me.
- NGH5. When I play outside, adults who live near me watch over me.
- NGH6. I can ask adults who live near me for help.
- NGH7. Adults who live near me know my name.

The second set of questions assesses students' perceptions of how much their teachers care about them:

- TCH17. My teacher and I get along well.
- TCH18. My teacher listens to what I have to say.
- TCH19. When I try hard or do a good job, my teacher makes me feel good.
- TCH20. When I raise my hand, my teacher calls on me.
- TCH21. My teacher lets me know he or she cares about my schoolwork.
- TCH22. When I don't understand something, my teacher helps me.

Both sets of questions have the following ordinal response options: #emph[Never (1)], #emph[Sometimes (2)], #emph[Often (3)], #emph[Always (4)].

We will create a new object that contains only the variables we want to analyze. Researchers can name the object anything they want. Here we call it scale13 because it contains 13 variables, and we list the names of the variables we want from the data set.

#block[
#Skylighting(([#NormalTok("scale13 ");#OtherTok("<-");#NormalTok(" (ESSP4EFA[,");#FunctionTok("c");#NormalTok("(");#StringTok("\"TCH17\"");#NormalTok(", ");#StringTok("\"TCH18\"");#NormalTok(", ");#StringTok("\"TCH19\"");#NormalTok(", ");#StringTok("\"TCH20\"");#NormalTok(", ");#StringTok("\"TCH21\"");#NormalTok(", ");#StringTok("\"TCH22\"");#NormalTok(",     ");],
[#NormalTok("                        ");#StringTok("\"NGH1\"");#NormalTok(", ");#StringTok("\"NGH2\"");#NormalTok(", ");#StringTok("\"NGH3\"");#NormalTok(", ");#StringTok("\"NGH4\"");#NormalTok(",  ");#StringTok("\"NGH5\"");#NormalTok(",  ");#StringTok("\"NGH6\"");#NormalTok(", ");],
[#NormalTok("                        ");#StringTok("\"NGH7\"");#NormalTok(")])");],
[#FunctionTok("head");#NormalTok("(scale13)");],));
#block[
#Skylighting(([#NormalTok("  TCH17 TCH18 TCH19 TCH20 TCH21 TCH22 NGH1 NGH2 NGH3 NGH4 NGH5 NGH6 NGH7");],
[#NormalTok("1     4     4     4     3     4     4    1    2    4    2    2    4    2");],
[#NormalTok("2     4     4     4     4     4     4    4    4    2    4    4    4    4");],
[#NormalTok("3     4     4     4     4     4     4    4    2    4    2    2    4    3");],
[#NormalTok("4     4     4     4     4     4     4    4    4    4    3    4    3    4");],
[#NormalTok("5     4     4     4    NA     4     2    3    2    3    2    2    1    4");],
[#NormalTok("6     4     4     4     4     4     4    4    2    4    4    4    2    4");],));
]
]
It is critical to know your data before starting analyses. We will look at the univariate statistics for the 13 variables.For this analysis, we will use the #strong[describe] function from the #emph[psych] package.

#block[
#Skylighting(([#FunctionTok("describe");#NormalTok("(scale13)");],));
#block[
#Skylighting(([#NormalTok("      vars   n mean   sd median trimmed  mad min max range  skew kurtosis   se");],
[#NormalTok("TCH17    1 650 3.47 0.80      4    3.62 0.00   1   4     3 -1.31     0.69 0.03");],
[#NormalTok("TCH18    2 649 3.43 0.86      4    3.57 0.00   1   4     3 -1.22     0.23 0.03");],
[#NormalTok("TCH19    3 645 3.56 0.76      4    3.72 0.00   1   4     3 -1.54     1.23 0.03");],
[#NormalTok("TCH20    4 646 2.94 0.87      3    2.94 1.48   1   4     3 -0.02    -1.38 0.03");],
[#NormalTok("TCH21    5 647 3.37 0.91      4    3.53 0.00   1   4     3 -1.21     0.28 0.04");],
[#NormalTok("TCH22    6 647 3.56 0.77      4    3.72 0.00   1   4     3 -1.54     1.13 0.03");],
[#NormalTok("NGH1     7 654 3.40 0.92      4    3.56 0.00   1   4     3 -1.22     0.09 0.04");],
[#NormalTok("NGH2     8 651 2.63 1.14      2    2.66 1.48   1   4     3 -0.02    -1.44 0.04");],
[#NormalTok("NGH3     9 653 3.12 0.92      3    3.19 1.48   1   4     3 -0.52    -1.00 0.04");],
[#NormalTok("NGH4    10 651 2.63 1.12      3    2.66 1.48   1   4     3 -0.06    -1.38 0.04");],
[#NormalTok("NGH5    11 653 2.69 1.13      3    2.74 1.48   1   4     3 -0.13    -1.42 0.04");],
[#NormalTok("NGH6    12 649 2.94 1.09      3    3.05 1.48   1   4     3 -0.43    -1.26 0.04");],
[#NormalTok("NGH7    13 647 3.32 0.98      4    3.48 0.00   1   4     3 -1.12    -0.12 0.04");],));
]
]
Look over the sample size, means, standard deviations, and minimum and maximum values for each variable and make sure they are what you expect.

In the describe output here, the number of cases with values on each variable is reasonable. There are 645 to 654 cases for each variable out of file's 682 total sample size. The minimum and maximum values are 1 and 4, which matches how the variables are coded. The range of the scores is 3 (from 1 to 4) meaning the midpoint is 2.5. All of the means are above the midpoint and some are well over 3. That means most students choose often or always in response to the ESSP questions--the most positive responses. The standard deviations indicate there is variation in scores around the means between 26% to 38% of the range.

It is also helpful use the R #emph[apply] function to do a quick look at response frequencies. This examination will tell us if we have sufficient numbers of responses in each category to continue with the analysis. The arguments for this are as follows: #strong[X = scale13] designates the data file, #strong[MARGIN = 2] indicates we want a column summary, and #strong[FUN = table] indicates we want results to be displayed in a table.

#block[
#Skylighting(([#FunctionTok("apply");#NormalTok("(");#AttributeTok("X =");#NormalTok(" scale13, ");],
[#NormalTok("      ");#AttributeTok("MARGIN =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("      ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  TCH17 TCH18 TCH19 TCH20 TCH21 TCH22 NGH1 NGH2 NGH3 NGH4 NGH5 NGH6 NGH7");],
[#NormalTok("1    15    19    10    10    34    10   29  124   24  126  119   76   46");],
[#NormalTok("2    81   101    76   234    90    82  112  212  168  194  193  176  102");],
[#NormalTok("3   138   113   102   188   125    91   79   96  168  128  112  106  101");],
[#NormalTok("4   416   416   457   214   398   464  434  219  293  203  229  291  398");],));
]
]
In this output, we see the number of respondents who chose each of the four response options. As expected by the ordinal measurement level and means from the describe command, scores on the variables are not normally distributed. The distributions also vary substantially across the variables, even though they all have the same response options. The lowest frequencies occur in TCH19, TCH20, and TCH22. Only 10 children (1.55% of the sample) chose response 1 for those variables. The low counts may cause analysis problems later due to empty or "sparse" cells in cross-tabulations involving those variables. We will proceed as planned, but will be prepared to collapse response options 1 and 2 for the three variables into one response option with more cases.

== Step 2: Determine the Type of Correlations to Analyze and Evaluate Adequacy
<step-2-determine-the-type-of-correlations-to-analyze-and-evaluate-adequacy>
The measurement level and distributions of analysis variables determine which type of correlations should be analyzed. Pearson correlations assume that variables are continuous and normally distributed. Like most social work scale items, however, our variables are ordinal, meaning the numbers representing responses do not correspond to true quantitative values. In addition, the variables are not normally distributed. Therefore we must use polychoric correlations. We'll learn more about polychoric correlations in the section on CFA, but for now, just know that they are calculated differently than Pearson correlations, based in part on pairwise cross-tabulations.

Below we ask R to create a polychoric correlation matrix for our variables. After creating the polychoric matrix, we can ask R to present it in two different ways. The first is a simple printout of the matrix. The first line of code below asks for the matrix poly\_values13 to be created as a new object. The #strong[na.rm] syntax removes cases with missing values from the analysis. This is not the best way to handle missing values, but for now we will use it. The second line asks for matrix to be printed out and with values to two decimal points.

#block[
#Skylighting(([#NormalTok("poly_values13 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("polychoric");#NormalTok("(scale13, ");#AttributeTok("na.rm =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#FunctionTok("round");#NormalTok("(poly_values13");#SpecialCharTok("$");#NormalTok("rho, ");#DecValTok("2");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("      TCH17 TCH18 TCH19 TCH20 TCH21 TCH22 NGH1 NGH2 NGH3 NGH4 NGH5 NGH6 NGH7");],
[#NormalTok("TCH17  1.00  0.55  0.48  0.30  0.51  0.47 0.38 0.23 0.17 0.11 0.21 0.15 0.11");],
[#NormalTok("TCH18  0.55  1.00  0.48  0.39  0.41  0.59 0.39 0.14 0.21 0.17 0.16 0.17 0.15");],
[#NormalTok("TCH19  0.48  0.48  1.00  0.35  0.45  0.48 0.32 0.18 0.28 0.13 0.19 0.25 0.16");],
[#NormalTok("TCH20  0.30  0.39  0.35  1.00  0.38  0.34 0.24 0.24 0.14 0.09 0.12 0.20 0.17");],
[#NormalTok("TCH21  0.51  0.41  0.45  0.38  1.00  0.46 0.19 0.21 0.25 0.19 0.20 0.20 0.23");],
[#NormalTok("TCH22  0.47  0.59  0.48  0.34  0.46  1.00 0.33 0.18 0.25 0.10 0.18 0.27 0.17");],
[#NormalTok("NGH1   0.38  0.39  0.32  0.24  0.19  0.33 1.00 0.31 0.37 0.15 0.30 0.30 0.21");],
[#NormalTok("NGH2   0.23  0.14  0.18  0.24  0.21  0.18 0.31 1.00 0.21 0.37 0.37 0.46 0.19");],
[#NormalTok("NGH3   0.17  0.21  0.28  0.14  0.25  0.25 0.37 0.21 1.00 0.16 0.23 0.30 0.29");],
[#NormalTok("NGH4   0.11  0.17  0.13  0.09  0.19  0.10 0.15 0.37 0.16 1.00 0.34 0.33 0.17");],
[#NormalTok("NGH5   0.21  0.16  0.19  0.12  0.20  0.18 0.30 0.37 0.23 0.34 1.00 0.41 0.29");],
[#NormalTok("NGH6   0.15  0.17  0.25  0.20  0.20  0.27 0.30 0.46 0.30 0.33 0.41 1.00 0.33");],
[#NormalTok("NGH7   0.11  0.15  0.16  0.17  0.23  0.17 0.21 0.19 0.29 0.17 0.29 0.33 1.00");],));
]
]
Remember that correlation matrices have 1.0s on the diagonal and the same values above and below the diagonal. The second way to view the polychoric correlations is with a color-coded lower diagonal matrix. With color-coding and the options below, this matrix is easier to read and interpret than the first matrix. The syntax below requests the matrix, which we'll use to evaluate the adequacy of the correlations.

- #strong[poly\_values13\$rho] refers R to the correlations (rho) in the new polychoric matrix object).
- The #strong[method = "number"] argument tells R to print the correlation values in the cells of the matrix.
- The #strong[number.cex] and #strong[tl.cex] arguments control the size of the text in the matrix.
- The #strong[diag = FALSE] option tells R not to print the diagonal values, which are all 1.0 in a correlation matrix.
- #strong[type = "lower"] tells R to only print the lower half of the matrix. (The values above the diagonal mirror the values below.)

#Skylighting(([#FunctionTok("corrplot");#NormalTok("(poly_values13");#SpecialCharTok("$");#NormalTok("rho, ");],
[#NormalTok("         ");#AttributeTok("method=");#StringTok("\"number\"");#NormalTok(", ");],
[#NormalTok("         ");#AttributeTok("number.cex =");#NormalTok(" .");#DecValTok("8");#NormalTok(", ");],
[#NormalTok("         ");#AttributeTok("tl.cex =");#NormalTok(" .");#DecValTok("8");#NormalTok(", ");],
[#NormalTok("         ");#AttributeTok("diag =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("         ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"lower\"");#NormalTok(")");],));
#box(image("EFA1_files/figure-typst/unnamed-chunk-7-1.svg"))

In the matrix obtained with #emph[corrplot], darker values indicate stronger correlations. Looking down the columns and across the rows, we can easily see which correlations are strongest and weakest. Two questions to ask while examining the correlations are:

- Is there at least one correlation for each variable with an absolute value over .30? Variables with only low correlations with other variables are unlikely to factor well. NGH3 and NGH7 meet the criterion but have only one correlation over .30; they share little variance with other variables and may not perform well in the analysis.

- Are any of the correlations so high that they might cause collinearity problems in the analysis? Bivariate correlations with absolute values over .85 or .90 may cause problems with the EFA because they may “look” like redundant variables to the computer program. The darkest correlations in our matrix are in the high .50 range. Excessively high correlations are not a problem for us.

You can proceed to the EFA regardless of the answers to the two questions above, but being aware of potential issues helps you more quickly solve problems if they occur in the analysis. We can keep NGH3 and NGH7 in the analysis, but expect they may not perform well.

The literature on EFA mentions two other methods of getting information about the characteristics of data to be analyzed: Bartlett's Test of Sphericity (BTS) and the Kaiser-Meyer-Olkin Measure of Sampling Adequacy (KMO). They are essentially other ways to examine inter-item correlations. Even though they have traditionally been reported, they really don't tell us anything the factor analysis results won't tell us, so we will not discuss them here.

A number of analysis and output decisions have to be made before running a factor analysis. Steps 3 and 4 describe two major decisions.

== Step 3: Choose an Appropriate Extraction Method
<step-3-choose-an-appropriate-extraction-method>
The extraction method is the mathematical procedure used to generate the factor solution. The choice of an extraction or estimation method is based on the measurement level and distributional characteristics of the data. Three common EFA extraction methods are Maximum Likelihood (ML), Generalized Least Squares (GLS), and Principal Axis Factoring (PAF). ML is a desirable extraction method when variables are approximately normally distributed and continuous because it provides additional fit information and population estimates. When data are interval-level or higher but moderately non-normal, GLS can be used. PAF is recommended for variables that are highly non-normal because the method makes few distributional assumptions. PAF will almost always be the most appropriate option for social work researchers using ordinal and non-normal variables.

Factor analysis procedures such as ML, GLS, and PAF aim to find factor solutions that explain only the variance in analysis variables that is #strong[shared] with other variables. Variance in each variable that is unrelated to other variables is assumed to be unrelated to the construct being measured by the set of items. Therefore, it is excluded from the analysis. This approach yields factors that best represent the latent constructs measured by items in the analysis. Any unrelated phenomena that may be partially captured by individual variables do not "taint" the solution. Note that Principal Components Analysis PCA is the default extraction method in some statistical programs. However, PCA is not a true factor analysis method. PCA is a data reduction technique that aims to explain #strong[all] the variance of each variable. In the R fa function, the default extraction method is PAF, "pa" in R syntax. PAF is the appropriate extraction method for the ordinal ESSP variables.

== Step 4: Choose an Appropriate Rotation Method
<step-4-choose-an-appropriate-rotation-method>
Although researchers are sometimes interested in the qualities of just one scale, they often have sets of items that measure more than one construct. EFA results are especially informative when items measuring more than one construct are tested at the same time. Items that measure the same construct should be more highly correlated with each other than with items measuring other constructs. The analysis can therefore provide information about convergent and discriminant validity.

Rotation methods can be #emph[orthogonal] or #emph[oblique]. The extracted factors in an orthogonal solution are uncorrelated. Because it is typical that constructs being studied by social scientists are correlated, a recommended oblique rotation method called promax is appropriate for the analysis. (Thompson, 2004; Costello & Osbourne, 2005). The rotated factor solution will include inter-factor correlations.

Rotation will be easier to understand when we get to the output of an actual analysis. The important thing to remember is that rotation is a mathematical trick that is conducted for humans and their limited spatial capacities. Rotation moves a set of factor loadings through space so that underlying mathematical relationships among scores are maintained but the relationships between items and axes representing factors is more obvious to humans.

Some programs present an "unrotated" solution by default. In R, the default is to present a promax rotated solution. An unrotated solution can be obtained with the rotate = "none" option. Later, we will look at an unrotated solution just to demonstrate why rotation is important.

== Step 5: Specify and Run the Factor Model
<step-5-specify-and-run-the-factor-model>
EFA tests what are called "common factor models." In a common factor model, the relationship of each item to each factor is modeled The magnitude of the factor loadings indicates the relative strength of each item's relationship with each extracted factors. The goal is to identify separate sets of items that collectively measure each factor as evidenced by higher factor loadings on one factor.

The specification of an exploratory factor model is quite simple in R. It involves indicating the variables to be factored and the number of factors to be extracted. If extraction and rotation methods that are not the defaults (pa and promax), other options can be specified. Typically, multiple analyses will be done in order to compare solutions with different numbers of factors and sometimes with different variables. After evaluating a factor solution, for example, the researcher may decide to rerun the analysis with two factors instead of one and/or with the removal of one poorly performing item.

To demonstrate different factor analysis options and their results, we will run five models. The examples demonstrate a number a range of desirable and undesirable EFA results and strategies to remedy problems.

- Model 13.1--One factor, 6 Teacher and 7 Neighborhood Items
- Model 13.2U--Two factors, 6 Teacher and 7 Neighborhood Items, Unrotated
- Model 13.2R--Two factors, 6 Teacher and 7 Neighborhood Items, Promax Rotated
- Model 12.2R--Two factors, 6 Teacher and 6 Neighborhood Items, Promax Rotated
- Model 12.3R--Three factors, 6 Teacher and 6 Neighborhood Items, Promax Rotated

=== Model 13.1: 1-Factor, Unrotated, 13 Items
<model-13.1-1-factor-unrotated-13-items>
In the syntax below we specify a 1-factor model of the 13 items.

Path Diagram 1: One-Factor Model with 13 Items

#box(image("EFAPD1factor13.png"))

In the path diagram, the circle is the latent factor that represents the phenomenon being measured. The arrows pointing from the factor to the items illustrate how EFA assumes the unobservable quantity of the latent phenomenon possessed by each individual causes them to choose certain response options for items. For example, if we call the latent variable "Caring Adults," the unobservable level of adult caring perceived by each child influences how they respond to each item we have created to measure caring from neighbors and teachers.

In the syntax below, we use the #strong[fa] function from the #emph[psych] package. We do not ask for rotation because the model has only one factor. The various parts of the syntax are as follows:

- #strong[factor13.1] in the first line of syntax below is the name of a new object that resulted from the factor analysis (fa) of scale13.
- #strong[nfactors = 1] means we want a 1-factor solution.
- #strong[n.obs] tells R the polychoric matrix is based on 682 cases.
- #strong[fm = "pa"] means we want a principal axis analysis.
- #strong[cor = "poly"] tells R to analyze the polychoric matrix.
- the #strong[print] arguments ask for the obtained factors loadings to be printed out to 2 decimal points.
- And #strong[cutoff = .3] tells R to print only factor loadings over .30. Typically (but not always) we consider loadings below .30 as unacceptable.

The last two lines of code ask for the communality and uniqueness values to be printed. Communality is the percentage of variance in each item that is explained by the factor solution. Uniqueness is the percentage of variance in each item that is #emph[not] explained by the factor solution.

#block[
#Skylighting(([#NormalTok("factor13");#FloatTok(".1");#NormalTok(" ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("fa");#NormalTok("(scale13,  ");],
[#NormalTok("                 ");#AttributeTok("nfactors =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("fm=");#StringTok("\"pa\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("cor=");#StringTok("\"poly\"");#NormalTok(")");],
[#FunctionTok("print");#NormalTok("(factor13");#FloatTok(".1");#SpecialCharTok("$");#NormalTok("loadings, ");#AttributeTok("cutoff =");#NormalTok(" .");#DecValTok("3");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("Loadings:");],
[#NormalTok("      PA1  ");],
[#NormalTok("TCH17 0.634");],
[#NormalTok("TCH18 0.656");],
[#NormalTok("TCH19 0.636");],
[#NormalTok("TCH20 0.487");],
[#NormalTok("TCH21 0.616");],
[#NormalTok("TCH22 0.655");],
[#NormalTok("NGH1  0.553");],
[#NormalTok("NGH2  0.451");],
[#NormalTok("NGH3  0.439");],
[#NormalTok("NGH4  0.332");],
[#NormalTok("NGH5  0.434");],
[#NormalTok("NGH6  0.492");],
[#NormalTok("NGH7  0.363");],
[],
[#NormalTok("                 PA1");],
[#NormalTok("SS loadings    3.658");],
[#NormalTok("Proportion Var 0.281");],));
]
#Skylighting(([#FunctionTok("print");#NormalTok("(factor13");#FloatTok(".1");#SpecialCharTok("$");#NormalTok("communality, ");#AttributeTok("digits=");#DecValTok("2");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("TCH17 TCH18 TCH19 TCH20 TCH21 TCH22  NGH1  NGH2  NGH3  NGH4  NGH5  NGH6  NGH7 ");],
[#NormalTok(" 0.40  0.43  0.40  0.24  0.38  0.43  0.31  0.20  0.19  0.11  0.19  0.24  0.13 ");],));
]
#Skylighting(([#FunctionTok("print");#NormalTok("(factor13");#FloatTok(".1");#SpecialCharTok("$");#NormalTok("uniqueness, ");#AttributeTok("digits=");#DecValTok("2");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("TCH17 TCH18 TCH19 TCH20 TCH21 TCH22  NGH1  NGH2  NGH3  NGH4  NGH5  NGH6  NGH7 ");],
[#NormalTok(" 0.60  0.57  0.60  0.76  0.62  0.57  0.69  0.80  0.81  0.89  0.81  0.76  0.87 ");],));
]
]
Evaluate the Solution Statistically. In the table above, the PA1 column heading refers to the first (and only) factor extracted in the PAF. Items with higher factor loadings are better at measuring the construct. Loadings in the .30s and .40s for the neighborhood variables are not desirable; factor loadings in the .50s and .60s are acceptable, but we would prefer .70s and .80s, possibly even low .90s. The values we are seeing are consistent with the small to moderate polychoric correlations we reviewed earlier.

Below the factor loadings in the table, there are two numbers for PA1. The first number is the sum of squares of the solution. It indicates that of the 13 units of variance in the observed variables, 3.6 are explained by the 1-factor solution. The second number tells us that 3.6 represents 28% of the 13 units of variance. We would prefer a much higher number.

Below the sum of squares and proportion of variance, there are two rows of item-level information. Although it is not labeled, the first row provides the percent of variance of each #emph[item] that is explained by the solution (variously called h2, squared multiple correlation, smc). In a 1-factor solution, the h2 values equal the squared loadings. We want these values to be high; at least .5. The second row indicates the percentage of variance in each item that is not explained by the factor solution (variously called u2, residual variance, uniqueness). #emph[h2] and #emph[u2] are complements of each other; the explained variance and unexplained variance add up to 100% of the observed variance of each variable. All of the unique variances are substantially higher than their corresponding smcs, which is not desirable.

We have plenty of statistical evidence that the 1-factor solution is not adequate. Many of the factor loadings are low; the proportion of the original 13 total units of variance that is explained is low; and the percentage of explained variance of individual items is low. Also, the unexplained variance of most items is substantially higher than the explained variance.

Evaluate the Solution Theoretically. The solution is also not theoretically satisfactory. Theoretical/conceptual adequacy is as important as statistical viability. A model that is statistically sound but does not make theoretical sense is not acceptable. Similarly, a model that makes sense theoretically but does not meet statistical criteria is not acceptable. Our 1-factor solution does not make theoretical sense because the items seem to measure support in two different environments: the neighborhood and the classroom. Although it is possible to consider the possibility of a single "adult support" factor, it seems likely that neighborhood and school experiences are distinct. In combination with the weak statistical findings, the theoretical shortcomings suggest we should seek a better model.

Even when a rigorous scale development process has been undertaken, EFA results often reveal that one or more items are not strong measures of a construct, that an item is associated with more than one factor, or that two factors are so highly correlated they should be treated as one factor. Because EFA is exploratory, we can respecify the model and run additional analyses. Options are to respecify the number of factors and/or remove poorly performing items. We'll start by respecifying the number of factors because deleting items should be a last resort. It is advisable to make only one modification at a time.

== Step 6: Decide How Many Factors to Retain
<step-6-decide-how-many-factors-to-retain>
Deciding on the number of factors can be a difficult process in factor analysis. However, with items that have been carefully developed through the scale development steps we have discussed so far, the number of factors is often immediately clear. This is especially true if the analysis includes items hypothesized to measure only one construct. Even if one viable factor is expected, an EFA solution generates (extracts) as many factors as there are variables. Ideally it is very clear that most factors are not viable or plausible. Statistical evidence includes having no items with high loadings, items with adequate loadings do not collectively represent a meaningful construct, and explaining little of the collective variance of variables in the model. Solutions for models with many variables and expected factors can be particularly more challenging to interpret.

In analyses of large sets of variables representing multiple constructs, researchers often use information from an initial analysis to guide choices about subsequent models. They run multiple EFAs requesting different numbers of factors and sometimes including more or fewer variables to see which solution is statistically and theoretically the best. Based on the results of our initial unsatisfactory model we suspect we have more than one factor. Let's look at strategies for choosing other factor structures. Three common strategies are following the Kaiser rule, using a scree plot, and running a parallel analysis. We'll focus on the first two, but briefly describe parallel analysis so you know what it is.

The total amount of variance that can be explained in an EFA equals the sum of the amount of variance each of the 13 variables shares with other variables in the analysis. That amount of shared variance in each variable is standardized to 1 unit. In an EFA with 13 variables therefore, there are 13 units of variance that could be explained by the solution. An EFA will never explain 100% of the variance unless all variables are perfectly correlated. The procedure is designed to simplify a set of variables into a smaller set of variables that will inevitably explain less than 100% of the original variables' variance.

In the EFA output, a number called an #emph[eigenvalue] is reported for each factor extracted. It represents the amount of variance that is explained by the factor(s) (3.6 out of 13 units in our example). Programs also indicate the proportion of variance each factor explains (3.6/13 = 28% in our example). Eigenvalues are central to the interpretation of factor solutions; they are used in each of the three methods described below for determining the number of factors to retain.

=== Method 1: Kaiser Rule
<method-1-kaiser-rule>
The Kaiser rule suggests retaining all factors that have eigenvalues over 1.0. Any factor that explains more than 1 unit of variance explains more variance than any one variable and is therefore useful for reducing our set of variables to a smaller set of new composite variables (factors). In reality, we hope for factors that explain substantially more than 1 unit of variance; and factors explaining between 1.0 and 1.3 or even 1.4 units are often not theoretically meaningful.

Most EFA programs use the Kaiser rule by default, reporting a solution that includes factor loadings for just those factors with eigenvalues over 1.0. However, users can override the default if they want to test models with more or fewer factors. Below we ask for the eigenvalues for factors extracted in our first model (Path Diagram 1). The options line of code requests eigenvalues out to two digits. The second requests eigenvalues for all 13 possible factors. The line #emph[sc\$eigen\_EFA] asks R to print the values.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],
[#NormalTok("sc ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("SCREE");#NormalTok("(poly_values13");#SpecialCharTok("$");#NormalTok("rho, ");],
[#NormalTok("            ");#AttributeTok("eigen_type =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"EFA\"");#NormalTok("))");],
[#NormalTok("sc");#SpecialCharTok("$");#NormalTok("eigen_EFA");],));
#block[
#Skylighting(([#NormalTok(" [1]  3.6577  1.0184  0.2073  0.1372  0.0367 -0.0018 -0.0356 -0.1015 -0.1199");],
[#NormalTok("[10] -0.2208 -0.2752 -0.2997 -0.3452");],));
]
]
Following the Kaiser rule, we would conclude the variables capture two factors. However, the 2nd factor has an eigenvalue of just over 1.0 and may not be viable statistically and/or theoretically.

=== Method 2: Number of Factors
<method-2-number-of-factors>
Path Diagram 2 plots the eigenvalues generated in Method 1 into a graph called a scree plot. (Scree is the term for boulders scattered at the base of a mountain.) See the resemblance? Eigenvalues are on the y axis and the number of factors that are possible in an analysis (which in our example is 13) are along the x axis. In the syntax below, #emph["scree(poly\_values13\$rho,"] asks for the scree plot based on our polychoric correlation matrix. The #strong[factors = TRUE] and #strong[pc = FALSE] arguments tells R to plot the eigenvalues of the factor analysis, not a principal components analysis. The #strong[main] argument provides the title of the graph.

#Skylighting(([#FunctionTok("scree");#NormalTok("(poly_values13");#SpecialCharTok("$");#NormalTok("rho, ");],
[#NormalTok("      ");#AttributeTok("factors =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("      ");#AttributeTok("pc =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("      ");#AttributeTok("main=");#StringTok("\"Scree Plot of Eigenvalues\"");#NormalTok(") ");],));
#box(image("EFA1_files/figure-typst/unnamed-chunk-10-1.svg"))

The graphic representation of the eigenvalues can also be used to conduct what is called the “pencil test” by some. If you laid a pencil along the most horizontal part of the scree plot, and looked at how many factors lie clearly above the pencil, you would conclude that it is best to retain two factors. In other words, the correct number of factors is expected to be the number above the point at which the slope of the line becomes abruptly more steep (also called the "elbow" of the plot).

=== Method 3: Parallel Analysis
<method-3-parallel-analysis>
A third method for determining the number of factors to retain is parallel analysis. Parallel analysis identifies the number of viable factors underlying a set of items by comparing eigenvalues obtained in a real EFA solution to eigenvalues obtained in multiple “parallel” EFA simulations carried out with random data and the same number of variables. Randomly generated variables are not expected to be strongly correlated. The number of factors in the solution from the actual data with eigenvalues exceeding corresponding values from factors in the solution based on random data are considered “real” factors. Parallel analysis is usually based on principal components analysis.

== Step 7: Rerun the Model and Choose the Final Model
<step-7-rerun-the-model-and-choose-the-final-model>
=== MODEL 13.2U: 2-Factor, Unrotated, 13 Items
<model-13.2u-2-factor-unrotated-13-items>
Given the inadequacy of the 1-factor model, the two eigenvalues above 1.0 (and rest far below 1.0) and the clarity of the scree plot, we have good reason to now specify a 2-factor model. Starting with the syntax for the 1-factor model, we change the name of the model to factor13.2, the number of factors to 2, the factor loading cutoff from .30 to .10 (just to see what that options looks like). Path Diagram 2 illustrates the specified model. In this #emph[common factor model], all items load on both factors, but we expect each item will load more highly on one factor than the other. The heavier lines from each factor to items in their domain (e.g., from the Teacher Cares factor to teacher items) illustrate this expectation.

Path Diagram 2: Two-Factor Model with 13 Items

#box(image("EFAPD2factor13.png")) We need a rotated solution when testing for two or more factors. First, however, we'll look at an unrotated solution to illustrate why it is hard to interpret and how rotation helps.

The first line of syntax now includes #emph[nfactors = 2] and #emph[rotate = "none"]. The rest of the syntax is the same as for Model 1 except the cutoff now equals .1 so we can get a fuller picture of loadings (unrotated solutions are likely to have many factor loadings below the .3 cutoff we used before). Below we call the model factor13.2U to indicate it is #emph[unrotated].

#block[
#Skylighting(([#NormalTok("factor13");#FloatTok(".2");#NormalTok("U ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("fa");#NormalTok("(scale13, ");],
[#NormalTok("                  ");#AttributeTok("nfactors =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("fm=");#StringTok("\"pa\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("cor=");#StringTok("\"poly\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("rotate =");#NormalTok(" ");#StringTok("\"none\"");#NormalTok(")");],
[#FunctionTok("print");#NormalTok("(factor13");#FloatTok(".2");#NormalTok("U");#SpecialCharTok("$");#NormalTok("loadings, ");],
[#NormalTok("      ");#AttributeTok("cutoff =");#NormalTok(" .");#DecValTok("1");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("Loadings:");],
[#NormalTok("      PA1    PA2   ");],
[#NormalTok("TCH17  0.641 -0.302");],
[#NormalTok("TCH18  0.671 -0.355");],
[#NormalTok("TCH19  0.636 -0.231");],
[#NormalTok("TCH20  0.482 -0.135");],
[#NormalTok("TCH21  0.612 -0.191");],
[#NormalTok("TCH22  0.660 -0.274");],
[#NormalTok("NGH1   0.546       ");],
[#NormalTok("NGH2   0.471  0.407");],
[#NormalTok("NGH3   0.436  0.161");],
[#NormalTok("NGH4   0.343  0.355");],
[#NormalTok("NGH5   0.453  0.408");],
[#NormalTok("NGH6   0.523  0.468");],
[#NormalTok("NGH7   0.366  0.237");],
[],
[#NormalTok("                PA1  PA2");],
[#NormalTok("SS loadings    3.75 1.17");],
[#NormalTok("Proportion Var 0.29 0.09");],
[#NormalTok("Cumulative Var 0.29 0.38");],));
]
]
The output now provides factor loadings for two factors. Note that loadings as low as .10 are listed because we asked for the lower cutoff. One variable has a loading less than .10--NGH1 on factor PA2--so that loading is not printed. In multiple-factor EFA solutions, researchers want to find "Simple Structure." Simple structure occurs when (a) all items in the analysis have a high loading on one factor and low loadings on the others, and (b) each factor has multiple high-loading items associated with it. Looking at the unrotated solution, it is clear that neither criterion for simple structure has been met. Several NGH variables have moderate loadings on both factors. Although the TCH variables have higher loadings on Factor 1, some also have loadings above .30 on PA2. The solution does not have simple structure.

R can provide us with a graphic representation of the factor loadings for the two factors. A factor plot for two factors has two axes and coordinates for the Teacher factor (PA1) and the Neighborhood factor (PA2) loadings for each item in the analysis. The data points are numbered in the order the items are listed in the loadings table. The x coordinate of each point is the loading of the item on PA1; the y coordinate is the loading of the item on PA2.

#Skylighting(([#FunctionTok("fa.plot");#NormalTok("(factor13");#FloatTok(".2");#NormalTok("U)");],));
#box(image("EFA1_files/figure-typst/unnamed-chunk-12-1.svg"))

The factor plot for the unrotated solution has data points scattered across the positive and negative values of x. Both coordinates for most of the items are far from 0 on both axes. Simple structure requires one loading to be near 0 and the other to be (relatively) high. The unrotated plot does not have simple structure! The plot can be compared to a rotated solution to illustrate why we request a rotated solution. First we have to rerun the model requesting a rotation.

=== MODEL 13.2R: 2-Factor, Promax-Rotated, 13-Items
<model-13.2r-2-factor-promax-rotated-13-items>
The syntax below requests a factor solution for the 13 items with a promax rotation. Promax rotation allows the two factors to be correlated, which is reasonable; we know our two factors are theoretically correlated. The syntax is the same as for the unrotated model except that #emph["promax"] replaces the "none" for rotation. To illustrate another option, we have also asked for all loadings by using a cutoff of 0 instead of .30. The factor structure model remains the same as illustrated in Path Diagram 2.

#block[
#Skylighting(([#NormalTok("factor13");#FloatTok(".2");#NormalTok("R ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("fa");#NormalTok("(scale13, ");],
[#NormalTok("                  ");#AttributeTok("nfactors =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("fm=");#StringTok("\"pa\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("cor=");#StringTok("\"poly\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("rotate =");#NormalTok(" ");#StringTok("\"promax\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("Loading required namespace: GPArotation");],));
]
#Skylighting(([#FunctionTok("print");#NormalTok("(factor13");#FloatTok(".2");#NormalTok("R");#SpecialCharTok("$");#NormalTok("loadings, ");#AttributeTok("cutoff =");#NormalTok(" ");#DecValTok("0");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("Loadings:");],
[#NormalTok("      PA1    PA2   ");],
[#NormalTok("TCH17  0.747 -0.078");],
[#NormalTok("TCH18  0.818 -0.124");],
[#NormalTok("TCH19  0.677 -0.001");],
[#NormalTok("TCH20  0.476  0.044");],
[#NormalTok("TCH21  0.622  0.034");],
[#NormalTok("TCH22  0.734 -0.038");],
[#NormalTok("NGH1   0.326  0.304");],
[#NormalTok("NGH2  -0.039  0.643");],
[#NormalTok("NGH3   0.166  0.355");],
[#NormalTok("NGH4  -0.083  0.533");],
[#NormalTok("NGH5  -0.052  0.636");],
[#NormalTok("NGH6  -0.058  0.731");],
[#NormalTok("NGH7   0.043  0.411");],
[],
[#NormalTok("                PA1  PA2");],
[#NormalTok("SS loadings    2.99 2.05");],
[#NormalTok("Proportion Var 0.23 0.16");],
[#NormalTok("Cumulative Var 0.23 0.39");],));
]
#Skylighting(([#NormalTok("factor13");#FloatTok(".2");#NormalTok("R");#SpecialCharTok("$");#NormalTok("Phi");],));
#block[
#Skylighting(([#NormalTok("     PA1  PA2");],
[#NormalTok("PA1 1.00 0.53");],
[#NormalTok("PA2 0.53 1.00");],));
]
]
According to the factor loadings, the rotated solution is notably better! Remember that this solution is mathematically equivalent to the unrotated solution in terms of the distance between data points in the factor plot; it has just been made more interpretable to humans by shifting data points closer to either the x or y axis, that is, making one coordinate for each pair as close to 0 as possible). All of the TCH items load adequately on PA1. TCH20's loading is a lower that we'd like, but it is acceptable. None of the TCH items load over .30 on PA2. The NGH factor is not as strong. It has three loadings below .50. NGH4 now loads adequately, but NGH3's loading is lower than desirable. The main problem however is that NGH1 "doubleloads"--it has loadings over .30 on both factors. It violates the rules of simple structure.

As expected, the distribution of variance explained is somewhat more equitable across the two factors than it was in the unrotated solution. PA1 now explains 23% of the 13 units of variance; PA2 explains 16% (it was 29% vs.~9% in the unrotated solution). Together they explain 39%, about the same as the unrotated solution. Rotation redistributes variance explained by factors, but doesn't change the total variance explained.

The factor loading plot also illustrates the improvement in simple structure resulting from the rotation (although the solution is still not ideal).

#Skylighting(([#FunctionTok("fa.plot");#NormalTok("(factor13");#FloatTok(".2");#NormalTok("R)");],));
#box(image("EFA1_files/figure-typst/unnamed-chunk-14-1.svg"))

The factor plot for the rotated solution has more data points closer to either the x or y axis, meaning one coordinate is close to 0. The teacher scale items (\#8-13) have scores close to 0 on PA2 (the y axis) and loadings from the .40s to over .80 on factor PA1. (Looking back at the loadings table, we see specifically that teacher items have loadings between .48 and .82 on PA1.) Five neighborhood items have loadings with absolute values near 0 on PA1. NGH1 has loadings near .30 on both factors, which is undesirable. NGH3's loadings are a bit higher on PA2 and a bit lower on PA1, but are still not ideal. As we saw in the loadings table, it is the coordinates for NGH1 that are the main problem for simple structure.

=== MODEL 12.2R: 2-Factor, Promax-Rotated, 12-Items
<model-12.2r-2-factor-promax-rotated-12-items>
Changing the number of factors is one strategy researchers have to improve their factor models. Another strategy is adding or removing variables from the model. After engaging in many scale development steps up to this point to obtain the seven neighborhood items, we prefer not to delete one, but NGH1 does not discriminate well between the two factors. We do not need to delete it from the dataset, and there may be times when it can be included in the NGH factor, but for the current analysis, we will delete it and rerun the factor model with 12 items.

Deleting items requires an additional step before running a new model. We need to create a new scale object that does not include NGH1. The syntax below creates a scale object called scale12 because it only has 12 items. Note that eigenvalues (and scree plot) will change when the variable list changes; we could look at them again, but we will just move on to the new model to see if the solution looks better without the problematic NGH1.

#block[
#Skylighting(([#NormalTok("scale12 ");#OtherTok("<-");#NormalTok(" (ESSP4EFA[,");#FunctionTok("c");#NormalTok("(");#StringTok("\"TCH17\"");#NormalTok(", ");#StringTok("\"TCH18\"");#NormalTok(", ");#StringTok("\"TCH19\"");#NormalTok(", ");#StringTok("\"TCH20\"");#NormalTok(", ");#StringTok("\"TCH21\"");#NormalTok(", ");#StringTok("\"TCH22\"");#NormalTok(",  ");],
[#NormalTok("                        ");#StringTok("\"NGH2\"");#NormalTok(", ");#StringTok("\"NGH3\"");#NormalTok(", ");#StringTok("\"NGH4\"");#NormalTok(",  ");#StringTok("\"NGH5\"");#NormalTok(",  ");#StringTok("\"NGH6\"");#NormalTok(", ");#StringTok("\"NGH7\"");#NormalTok(")])");],));
]
We also create a new polychoric correlation matrix for the 12 items in scale12. The syntax is the same as before, but we change the name of the new object to poly\_values12 and the scale object to scale12.

#block[
#Skylighting(([#NormalTok("poly_values12 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("polychoric");#NormalTok("(scale12, ");#AttributeTok("na.rm =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#NormalTok("poly_values12");],));
#block[
#Skylighting(([#NormalTok("Call: polychoric(x = scale12, na.rm = TRUE)");],
[#NormalTok("Polychoric correlations ");],
[#NormalTok("      TCH17 TCH18 TCH19 TCH20 TCH21 TCH22 NGH2 NGH3 NGH4 NGH5 NGH6");],
[#NormalTok("TCH17 1.00                                                        ");],
[#NormalTok("TCH18 0.55  1.00                                                  ");],
[#NormalTok("TCH19 0.48  0.48  1.00                                            ");],
[#NormalTok("TCH20 0.30  0.39  0.35  1.00                                      ");],
[#NormalTok("TCH21 0.51  0.41  0.45  0.38  1.00                                ");],
[#NormalTok("TCH22 0.47  0.59  0.48  0.34  0.46  1.00                          ");],
[#NormalTok("NGH2  0.23  0.14  0.18  0.24  0.21  0.18  1.00                    ");],
[#NormalTok("NGH3  0.17  0.21  0.28  0.14  0.25  0.25  0.21 1.00               ");],
[#NormalTok("NGH4  0.11  0.17  0.13  0.09  0.19  0.10  0.37 0.16 1.00          ");],
[#NormalTok("NGH5  0.21  0.16  0.19  0.12  0.20  0.18  0.37 0.23 0.34 1.00     ");],
[#NormalTok("NGH6  0.15  0.17  0.25  0.20  0.20  0.27  0.46 0.30 0.33 0.41 1.00");],
[#NormalTok("NGH7  0.11  0.15  0.16  0.17  0.23  0.17  0.19 0.29 0.17 0.29 0.33");],
[#NormalTok("[1] 1.00");],
[],
[#NormalTok(" with tau of ");],
[#NormalTok("          1      2     3");],
[#NormalTok("TCH17 -1.99 -1.046 -0.36");],
[#NormalTok("TCH18 -1.89 -0.897 -0.36");],
[#NormalTok("TCH19 -2.16 -1.111 -0.55");],
[#NormalTok("TCH20 -2.16 -0.312  0.44");],
[#NormalTok("TCH21 -1.62 -0.872 -0.29");],
[#NormalTok("TCH22 -2.16 -1.071 -0.57");],
[#NormalTok("NGH2  -0.88  0.040  0.42");],
[#NormalTok("NGH3  -1.79 -0.542  0.13");],
[#NormalTok("NGH4  -0.86 -0.021  0.49");],
[#NormalTok("NGH5  -0.91 -0.056  0.38");],
[#NormalTok("NGH6  -1.19 -0.284  0.13");],
[#NormalTok("NGH7  -1.47 -0.743 -0.29");],));
]
]
Now we can specify a fourth factor model analyzing the items in scale12. We can start with the syntax from the previous model, but we will change the name of the model to factor12.2 (12 items, 2 factors), and the scale object to scale12.

#block[
#Skylighting(([#NormalTok("factor12");#FloatTok(".2");#NormalTok(" ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("fa");#NormalTok("(scale12, ");],
[#NormalTok("                 ");#AttributeTok("nfactors =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("fm=");#StringTok("\"pa\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("cor=");#StringTok("\"poly\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("rotate =");#NormalTok(" ");#StringTok("\"promax\"");#NormalTok(")");],
[#FunctionTok("print");#NormalTok("(factor12");#FloatTok(".2");#SpecialCharTok("$");#NormalTok("loadings, ");#AttributeTok("cutoff =");#NormalTok(" .");#DecValTok("2");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("Loadings:");],
[#NormalTok("      PA1    PA2   ");],
[#NormalTok("TCH17  0.729       ");],
[#NormalTok("TCH18  0.797       ");],
[#NormalTok("TCH19  0.670       ");],
[#NormalTok("TCH20  0.473       ");],
[#NormalTok("TCH21  0.631       ");],
[#NormalTok("TCH22  0.726       ");],
[#NormalTok("NGH2          0.631");],
[#NormalTok("NGH3          0.333");],
[#NormalTok("NGH4          0.539");],
[#NormalTok("NGH5          0.621");],
[#NormalTok("NGH6          0.728");],
[#NormalTok("NGH7          0.406");],
[],
[#NormalTok("                PA1  PA2");],
[#NormalTok("SS loadings    2.81 1.90");],
[#NormalTok("Proportion Var 0.23 0.16");],
[#NormalTok("Cumulative Var 0.23 0.39");],));
]
#Skylighting(([#NormalTok("factor12");#FloatTok(".2");#SpecialCharTok("$");#NormalTok("Phi");],));
#block[
#Skylighting(([#NormalTok("    PA1 PA2");],
[#NormalTok("PA1 1.0 0.5");],
[#NormalTok("PA2 0.5 1.0");],));
]
]
The removal of NGH1 slightly changes the factor loadings but not the essential factor structure. The percentage of variance explained has also changed little. The main improvement is in the simple structure brought about by the elimination of NGH1. The interfactor correlation of .50 is presented in a 2 X 2 matrix. Below we ask for the rest of the important output for evaluating the model.

#block[
#Skylighting(([#FunctionTok("print");#NormalTok("(factor12");#FloatTok(".2");#SpecialCharTok("$");#NormalTok("communality)");],));
#block[
#Skylighting(([#NormalTok("TCH17 TCH18 TCH19 TCH20 TCH21 TCH22  NGH2  NGH3  NGH4  NGH5  NGH6  NGH7 ");],
[#NormalTok(" 0.49  0.56  0.46  0.25  0.44  0.51  0.38  0.19  0.26  0.36  0.50  0.19 ");],));
]
]
#block[
#Skylighting(([#FunctionTok("print");#NormalTok("(factor12");#FloatTok(".2");#SpecialCharTok("$");#NormalTok("uniquenesses)");],));
#block[
#Skylighting(([#NormalTok("TCH17 TCH18 TCH19 TCH20 TCH21 TCH22  NGH2  NGH3  NGH4  NGH5  NGH6  NGH7 ");],
[#NormalTok(" 0.51  0.44  0.54  0.75  0.56  0.49  0.62  0.81  0.74  0.64  0.50  0.81 ");],));
]
]
Most values in the h2 row are still below .50, consistent with loadings below .70. Conversely almost all values in the u2 row are above .50. Although better in important ways, the 2-factor solution is still not ideal.

Path diagrams are appealing and efficient ways to present the results of factor analyses. The diagram below presents loadings, the inter-factor correlation, and the uniquenesses of the 12 indicators. In common factor models, all items load at some level on all factors. Because the diagram would be very cluttered with all 24 loadings and because we are interested in the measurement of each construct by its strongest indicators, we have chosen to present only the primary loadings. The dotted lines remind us, however, that in EFA all items load on all factors--an important distinction from CFA.

Path Diagram 3: Final 2-Factor 12-Item Model (Standardized Coefficients) #box(image("EFAPDfinalEstimates.png")) A final important piece of information to consider is the correlation between the two factors. It is .50, a moderate correlation that indicates the variables are related to each other capture but distinct constructs. The interpretation of inter-factor correlations as desirable or undesirable depends on the measurement and/or substantive research hypotheses of the researcher. The only potentially problematic correlations would be those over .85 or .90 because they could suggest the factors are measures are tapping into virtually the same construct.

We will settle on the model represented in Path Diagram 3 as our final model. It has simple structure and theoretical validity and adequate, if not ideal, coefficients Its flaws are the low loading for NGH3 and relatively low percentages of variance explained. Still it has reduced the data from 13 variables into two viable factors. If we wanted to keep exploring solutions, our main option would be deleting items one at a time and evaluating the new solution. NGH3 would be a logical item to target first.

Just when you thought you had seen enough EFA models we will run one more!

=== Model 12.3R: 3-Factor, Promax-Rotated, 12-Items
<model-12.3r-3-factor-promax-rotated-12-items>
We have no reason to believe a 3-factor solution would be appropriate, but to help you recognize a solution with too many factors, we'll run a 3-factor model and walk through its results.

#block[
#Skylighting(([#NormalTok("factor12");#FloatTok(".3");#NormalTok(" ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("fa");#NormalTok("(scale12, ");],
[#NormalTok("                 ");#AttributeTok("nfactors =");#NormalTok(" ");#DecValTok("3");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("fm=");#StringTok("\"pa\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("cor=");#StringTok("\"poly\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("rotate =");#NormalTok(" ");#StringTok("\"promax\"");#NormalTok(")");],
[#FunctionTok("print");#NormalTok("(factor12");#FloatTok(".3");#SpecialCharTok("$");#NormalTok("loadings, ");#AttributeTok("cutoff =");#NormalTok(" .");#DecValTok("2");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("Loadings:");],
[#NormalTok("      PA1    PA2    PA3   ");],
[#NormalTok("TCH17  0.779        -0.213");],
[#NormalTok("TCH18  0.785              ");],
[#NormalTok("TCH19  0.642              ");],
[#NormalTok("TCH20  0.468              ");],
[#NormalTok("TCH21  0.615              ");],
[#NormalTok("TCH22  0.691              ");],
[#NormalTok("NGH2          0.772       ");],
[#NormalTok("NGH3                 0.485");],
[#NormalTok("NGH4          0.557       ");],
[#NormalTok("NGH5          0.473       ");],
[#NormalTok("NGH6          0.465  0.331");],
[#NormalTok("NGH7                 0.573");],
[],
[#NormalTok("                PA1  PA2   PA3");],
[#NormalTok("SS loadings    2.72 1.38 0.798");],
[#NormalTok("Proportion Var 0.23 0.12 0.067");],
[#NormalTok("Cumulative Var 0.23 0.34 0.408");],));
]
]
The results now include 3 factors: PA1, PA2, and PA3. This solution is a very good example of a solution with too many factors. The lack of simple structure and theoretical validity is immediately apparent.

PA1 is the teacher factor, which has consistently been satisfactory. The NGH variables now load on two factors. NGH3 and NGH7 were the weakest items on PA2 in the previous 2-factor solution. They have split off into PA3 along with a low double loading for TCH17. The fact that it is primarily the NGH variables that have split into two factors and that the teacher factor remains mostly intact is more evidence for the previous 2-factor solution.

== Conclusion: EFA in the Scale Development Process
<conclusion-efa-in-the-scale-development-process>
After the qualitative steps of a rigorous scale development process, researchers collect initial data from a sample of the intended users of the new scales. The first quantitative steps include looking closely at the univariate statistics and frequencies of scale variables. Because the ESSP variables are ordinal, we also created and examined a polychoric correlation matrix of the variables. This matrix is used in the EFA analysis. Whether we are testing a 1-factor or multi-factor model, EFA gives us preliminary information on the quality of our carefully constructed items. We hope to find that sets of items designed to measure each construct evidence strong relationships to the factors extracted in the analysis.

Because EFA is a preliminary and exploratory procedure, its results in conjunction with reliability analysis results, can be used to modify scales or items. Ideally, revised or new items can be cognitively tested before being added to a scale. A second pilot data collection and new EFA and reliability tests could be conducted on the revised scales. In reality, however, it may be feasible only to add the items to the scale before the next data collection in the scale development process.

== References
<references-3>
= Confirmatory Factor Analysis - Model Fitting
<confirmatory-factor-analysis---model-fitting>
== Introduction
<introduction-4>
Confirmatory Factor Analysis (CFA) is an advanced statistical technique used to evaluate how well multiple scale items collectively measure one or more latent constructs. CFA is based on the structural equation modeling approach and often follows EFA in the steps of scale development. It is not used only in scale development, however. Confirming the quality of the latent variable measurement model is a necessary first step in testing substantive hypotheses in general structural equation models--even if researchers are using scales that have been carefully developed and tested previously. Every time researchers test hypotheses using latent variables, they have to first confirm that their latent variables are adequate measures of their constructs @anderson_1988@bollen_1989.

Purposes of CFA include:

- Conducting rigorous advanced testing of new scales.
- Confirming that a scale being used in research and practice collects data that accurately reflect a latent construct.
- Determining if items available in an existing dataset can be used to create a viable latent variable for a construct the researcher is interested in.
- Testing research hypotheses with scores for constructs that have minimal error.

This vignette illustrates how to run and interpret results from a CFA process. We present a step-by-step example of a CFA of two widely used mental health scales.

== The CFA Process
<the-cfa-process>
CFA is commonly used in social work, psychology, education, and other social sciences. CFA, as the name implies, is a confirmatory procedure. Remember that in an #emph[EFA] with multiple factors, all indicators are allowed to load on all factors. The researcher then examines results to decide how many factors underlie the observed variables' scores and which indicators seem to measure which factors. In other words, #emph[the analysis tells the researcher] what the factor structure is. In contrast, in CFA, #emph[the researcher tells the analysis] what the factor structure is.The researcher specifies how many factors there are, which indicators load on each latent factor, and which factors are correlated.

A typical CFA process comprises the following steps and decisions.

- Step 1: Select Variables and Describe Data
- Step 2: Specify the Model and Analysis Procedures
- Step 3: Run the Model and Assess Model Fit
- Step 4. Address Causes of Inadequate Fit if Appropriate
- Step 5: If Fit Criteria are Met, Interpret Parameter Estimates
- Step 6: Consider Next Steps

== Load Packages and Data File
<load-packages-and-data-file-2>
In this analysis we will use the #emph[lavaan] package @rosseel_2012, the #emph[dplyr] package @dplyr_2023, the #emph[tidyr] package @tidyr_2024, and the #emph[knitr] package @xie_2025 for the analysis.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(psych) ");],
[#FunctionTok("library");#NormalTok("(lavaan)");],
[#FunctionTok("library");#NormalTok("(dplyr) ");],
[#FunctionTok("library");#NormalTok("(tidyr)");],
[#FunctionTok("library");#NormalTok("(knitr)");],));
]
Next, we read in our comma-separated data file using the #strong[read.csv] function. The #strong[file = "GADPHQnoMV.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that data values are separated by a comma. We are creating a datafile object called GADPHQ that will be referred to in later syntax. The #strong[head(GADPHQ)] function displays the first six rows of the data file so we confirm the data are being read correctly. The #strong[dim(GADPHQ)] function displays the dimensions of the data file (number of rows and columns). After reviewing the output for head and dim, we can feel confident that the data file has been read correctly.

#block[
#Skylighting(([#NormalTok("GADPHQ ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"GADPHQnoMV.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep =");#NormalTok(" ");#StringTok("\",\"");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(GADPHQ)");],));
#block[
#Skylighting(([#NormalTok("  GAD_1 GAD_2 GAD_3 GAD_4 GAD_5 GAD_6 GAD_7 PHQ_1 PHQ_2 PHQ_3 PHQ_4 PHQ_5 PHQ_6");],
[#NormalTok("1     1     0     0     0     3     2     2     0     0     0     1     0     0");],
[#NormalTok("2     0     0     0     0     0     1     0     1     0     0     1     1     0");],
[#NormalTok("3     0     0     0     0     0     1     0     0     0     0     1     0     0");],
[#NormalTok("4     0     0     0     0     0     0     0     1     0     0     0     0     0");],
[#NormalTok("5     0     0     0     0     0     1     0     1     0     1     0     0     0");],
[#NormalTok("6     3     2     1     3     3     1     1     1     1     1     1     0     2");],
[#NormalTok("  PHQ_7 PHQ_8 PHQ_9 gender age ID");],
[#NormalTok("1     0     0     0      1  74  1");],
[#NormalTok("2     0     0     0      1  55  2");],
[#NormalTok("3     0     0     0      2  46  3");],
[#NormalTok("4     0     0     0      1  42  4");],
[#NormalTok("5     0     0     0      2  72  5");],
[#NormalTok("6     1     0     0      2  30  6");],));
]
#Skylighting(([#FunctionTok("dim");#NormalTok("(GADPHQ)");],));
#block[
#Skylighting(([#NormalTok("[1] 3169   19");],));
]
]
== Step 1: Select Variables and Describe Data
<step-1-select-variables-and-describe-data>
=== Select Variables
<select-variables>
The GADPHQ data file contains responses from adults on two commonly used mental health screeners: the Generalized Anxiety Disorder 7 (GAD-7) and the Patient Health Questionnaire (PHQ-9) for major depressive disorder. The data were made available through a study conducted in Germany which was designed to examine the GAD-7 using Item Response Theory methods @jordan_2017. The data set contains complete responses for 3,169 adult primary care patients who took part in a study that aimed to evaluate a health care network for the treatment of somatoform disorders. All ethical approvals were obtained. The authors were committed to open data sharing and, thus, made their data set available for interested researchers.

The GAD-7 is a seven-item, self-report questionnaire used to screen for generalized anxiety disorder (GAD) @spitzer_2006. The GAD-7 asks respondents to indicate the frequency of the following (verbatim) anxiety symptoms over the past two weeks:

- Feeling nervous, anxious, or on edge
- Inability to stop or control worrying
- Worrying too much about different things
- Trouble relaxing
- Being restless
- Becoming easily annoyed or irritable
- Feeling afraid, as if something terrible might happen

The response categories are #emph[Not at all] (0), #emph[Several days] (1) #emph[More than half the days] (2), and #emph[Nearly every day] (3). In practice settings, item responses are summed to create a composite score that ranges from 0 to 21, with higher scores corresponding to higher feelings of generalized anxiety. The clinical cutoff for the GAD-7 is typically a score of 10 or higher, with 10-14 indicating a moderate level of anxiety and 15 to 21 indicating a severe level of anxiety. Based on these scores, clinicians may refer individuals for further evaluation.

The PHQ-9 is a nine-item, self-report questionnaire used to screen for major depressive disorder (MDD) @kroenke_2001. The PHQ-9 asks respondents to indicate the frequency of the following (verbatim) depressive symptoms over the past two weeks. It uses the same response options as the GAD-7:

- Little interest or pleasure in doing things
- Feeling down, depressed, or hopeless
- Trouble falling or staying asleep, or sleeping too much
- Feeling tired or having little energy
- Poor appetite or overeating
- Feeling bad about yourself---or that you are a failure or have let yourself or your family down
- Trouble concentrating on things, such as reading the newspaper or watching television
- Moving or speaking so slowly that other people could have noticed? Or the opposite---being so fidgety or restless that you have been moving around a lot more than usual
- Thoughts that you would be better off dead or of hurting yourself in some way

In practice settings, item responses are summed to create a composite score that ranges from 0 to 27, with higher scores corresponding to higher levels of depressive symptoms. The clinical cutoff for the PHQ-9 is typically a score of 10 or higher, with 10-14 indicating moderate depression, 15-19 indicating moderately severe depression, and 20-27 indicating severe depression. Based on these scores, clinicians may refer individuals for further evaluation.

=== Describe Data
<describe-data>
Now that the data file is loaded, we can get some univariate statistics on the variables. We can look at just the GAD items by creating a new object called GADSCALE with those seven items. The #emph[sapply] function presents the frequencies in a table. In addition to becoming familiar with the patterns of responses more generally, we want to be sure the sample sizes for all response options across the variables are sufficient. Note there is no firm rule about what constitutes "a sufficient number." In a sample of over 3,000 cases, frequencies below 100 might be considered undesirable. The lowest frequency below is for the response #emph[Nearly every day] for the item "being so restless that it is hard to sit still." Recoding variables to collapse two categories into one can resolve the problem of low frequencies. However, based on our admittedly arbitrary cutoff of 100, we will continue without recoding the variables.

#block[
#Skylighting(([#NormalTok("GADSCALE ");#OtherTok("<-");#NormalTok(" (GADPHQ[,");#FunctionTok("c");#NormalTok("(");#StringTok("\"GAD_1\"");#NormalTok(", ");#StringTok("\"GAD_2\"");#NormalTok(", ");#StringTok("\"GAD_3\"");#NormalTok(", ");#StringTok("\"GAD_4\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"GAD_5\"");#NormalTok(", ");#StringTok("\"GAD_6\"");#NormalTok(", ");#StringTok("\"GAD_7\"");#NormalTok(")])");],
[#FunctionTok("sapply");#NormalTok("(GADSCALE, ");],
[#NormalTok("       ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  GAD_1 GAD_2 GAD_3 GAD_4 GAD_5 GAD_6 GAD_7");],
[#NormalTok("0  1445  1886  1552  1322  2168  1441  2043");],
[#NormalTok("1  1170   863  1062  1134   673  1270   794");],
[#NormalTok("2   289   254   310   422   203   307   185");],
[#NormalTok("3   265   166   245   291   125   151   147");],));
]
]
We can also use the #emph[describe] function from the #emph[psych] package to obtain descriptive statistics for the GAD-7 items, including means, standard deviations, and medians. This information provides a more comprehensive understanding of the data distribution for each item. Consistent with the high frequencies we saw for the #emph[Not at All] response category above, the means for the GAD-7 items are relatively low--less than 1.0. Still, about one-half or more of the respondents reported feeling symptoms of anxiety #emph[Several Days] in the last 2 weeks or more frequently.

#block[
#Skylighting(([#FunctionTok("describe");#NormalTok("(GADSCALE)");],));
#block[
#Skylighting(([#NormalTok("      vars    n mean   sd median trimmed  mad min max range skew kurtosis   se");],
[#NormalTok("GAD_1    1 3169 0.80 0.92      1    0.65 1.48   0   3     3 1.05     0.28 0.02");],
[#NormalTok("GAD_2    2 3169 0.59 0.85      0    0.42 0.00   0   3     3 1.41     1.21 0.02");],
[#NormalTok("GAD_3    3 3169 0.76 0.92      1    0.61 1.48   0   3     3 1.09     0.30 0.02");],
[#NormalTok("GAD_4    4 3169 0.90 0.95      1    0.76 1.48   0   3     3 0.84    -0.26 0.02");],
[#NormalTok("GAD_5    5 3169 0.46 0.78      0    0.27 0.00   0   3     3 1.77     2.46 0.01");],
[#NormalTok("GAD_6    6 3169 0.74 0.82      1    0.61 1.48   0   3     3 1.03     0.60 0.01");],
[#NormalTok("GAD_7    7 3169 0.51 0.80      0    0.33 0.00   0   3     3 1.66     2.14 0.01");],));
]
]
The syntax below repeats the steps above for the PHQ-9 items. The pattern of responses on the PHQ is similar to that of the GAD-7 items, although there are also some differences. Close to or above 2,000 sample members chose the #emph[Not at all] response to several PHQ items; and fewer than 50 sample members chose the #emph[Nearly every day] response for PHQ 8 and 9. We will proceed without recodes, but will be alert for analysis problems with those two items later. Means for most PHQ items are lower than those for the GAD items, but two are higher (over 1.0).

#block[
#Skylighting(([#NormalTok("PHQSCALE ");#OtherTok("<-");#NormalTok(" (GADPHQ[,");#FunctionTok("c");#NormalTok("(");#StringTok("\"PHQ_1\"");#NormalTok(", ");#StringTok("\"PHQ_2\"");#NormalTok(", ");#StringTok("\"PHQ_3\"");#NormalTok(", ");#StringTok("\"PHQ_4\"");#NormalTok(", ");#StringTok("\"PHQ_5\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"PHQ_6\"");#NormalTok(", ");#StringTok("\"PHQ_7\"");#NormalTok(", ");#StringTok("\"PHQ_8\"");#NormalTok(", ");#StringTok("\"PHQ_9\"");#NormalTok(")])");],
[#FunctionTok("sapply");#NormalTok("(PHQSCALE, ");],
[#NormalTok("       ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  PHQ_1 PHQ_2 PHQ_3 PHQ_4 PHQ_5 PHQ_6 PHQ_7 PHQ_8 PHQ_9");],
[#NormalTok("0  1606  1965  1164  1055  1867  2294  1944  2601  2794");],
[#NormalTok("1  1169   873  1162  1311   865   593   883   413   274");],
[#NormalTok("2   234   208   436   460   277   145   218   113    63");],
[#NormalTok("3   160   123   407   343   160   137   124    42    38");],));
]
#Skylighting(([#FunctionTok("describe");#NormalTok("(PHQSCALE)");],));
#block[
#Skylighting(([#NormalTok("      vars    n mean   sd median trimmed  mad min max range skew kurtosis   se");],
[#NormalTok("PHQ_1    1 3169 0.67 0.82      0    0.52 0.00   0   3     3 1.23     1.05 0.01");],
[#NormalTok("PHQ_2    2 3169 0.52 0.78      0    0.36 0.00   0   3     3 1.54     1.87 0.01");],
[#NormalTok("PHQ_3    3 3169 1.03 1.01      1    0.91 1.48   0   3     3 0.70    -0.61 0.02");],
[#NormalTok("PHQ_4    4 3169 1.03 0.95      1    0.91 1.48   0   3     3 0.69    -0.42 0.02");],
[#NormalTok("PHQ_5    5 3169 0.60 0.85      0    0.44 0.00   0   3     3 1.36     1.07 0.02");],
[#NormalTok("PHQ_6    6 3169 0.41 0.77      0    0.22 0.00   0   3     3 2.03     3.51 0.01");],
[#NormalTok("PHQ_7    7 3169 0.53 0.79      0    0.37 0.00   0   3     3 1.51     1.74 0.01");],
[#NormalTok("PHQ_8    8 3169 0.24 0.58      0    0.10 0.00   0   3     3 2.68     7.34 0.01");],
[#NormalTok("PHQ_9    9 3169 0.16 0.50      0    0.02 0.00   0   3     3 3.61    14.08 0.01");],));
]
]
== Step 2: Specify the Model and Analysis Procedures
<step-2-specify-the-model-and-analysis-procedures>
Running the CFA in #emph[lavaan] takes two steps. The first step is to specify the factor model; the second is to fit the model using the #emph[cfa] function. The syntax for the model is shown below. The standard #strong[\<-] operator is used to create an object for use in the #emph[cfa] function. Here we name the scale object CFAGPmodel1 (short for CFA for GAD (G) and PHQ (P); we used 1 at the end of the object name to indicate this is the first model of the variables we are running) @chen_2024.

The syntax specifies a GAD factor measured by the seven GAD items, a PHQ factor measured by the nine PHQ items, and a covariance/correlation between the two factors. The symbol #strong[\=\~] indicates that the latent variable is #emph[measured by] the observed variables (indicators). The symbol #strong[#sub[]] indicates the two latent variables are correlated.

#block[
#Skylighting(([#NormalTok("CFAGPmodel1 ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  GAD =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + GAD_7");],
[#StringTok("  PHQ =~ PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + PHQ_6 + PHQ_7 + ");],
[#StringTok("         PHQ_8 + PHQ_9");],
[#StringTok("  GAD ~~ PHQ '");],));
]
== Step 3: Run the Model and Assess Model Fit
<step-3-run-the-model-and-assess-model-fit>
To run the model, we use the #emph[cfa()] function from the #emph[lavaan] package. Below we have called the analysis object #emph[runCFA1]. We will refer back to that object in subsequent syntax. The first two arguments in the #emph[cfa] function specify that the model to fit is CFAGPmodel1 and the data file to use is GADPHQ. The next two arguments tell Lavaan two additional important pieces of information. The GAD and PHQ variables are ordinal, which requires a different analysis matrix and a different estimator than the SEM defaults @bollen_1989@flora_2004. The estimator = "WLSMV" argument tells the program to use the Weighted Least Squares Mean and Variance Adjusted estimator (WLSMV) instead of Maximum Likelihood (ML). WLSMV uses a different algorithm for obtaining estimates and analyzes a polychoric correlation matrix instead of the usual covariance matrix. The #strong[ordered = TRUE] argument tells R that all variables are ordinal. Finally, the #strong[mimic = "MPlus"] argument asks #emph[lavaan] to mimic MPlus by using the computational procedures used in the MPlus program and produces output similar to that generated in MPlus. This output can be easier to read than the default #emph[lavaan] output.

#block[
#Skylighting(([#NormalTok("runCFA1 ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" CFAGPmodel1, ");],
[#NormalTok("          ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("          ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
=== Interpret Fit Indices
<interpret-fit-indices>
The analysis has been run and results are stored in the #emph[runCF1] object, but we want to see the results! We'll start by looking at model fit statistics. One way or another, all fit statistics provide information about the degree of similarity between the observed analysis matrix (our polychoric correlation matrix) and a corresponding matrix reproduced by the analysis. A well-specified model will fit the data well, meaning it is able to closely reproduce the correlations in the observed analysis matrix. Good model fit provides evidence that the model is plausible and we can proceed to interpret parameter estimates. Poor model fit indicates that the model is not consistent with the data. In the case of poor fit, researchers should not proceed to interpret parameter estimates; basically, we are rejecting the CFA model because it is not supported by the data.

Before conducting an analysis, researchers must pre-specify the fit index cutoffs they will use to evaluate their models and provide citations to justify their choices. We followed common recommendations for cutoffs that are summarized in a recent publication @west_2023. We sought a nonsignificant chi-square statistic, however, because of its sensitivity to sample size, we also proposed to examine other fit indices. We sought TLI and CFI values of .95 or higher, and an RMSEA point estimate below .06 with an upper 90% confidence interval also below .06. We will also examine the residual correlation matrix to determine if any residuals were above the recommended cutoff of .10, which would indicate poor reproduction of the analysis matrix @maydeau_2017.

First, we will request fit indices individually using the #strong[fitMeasures] function. We will start with the chi-square statistic.

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA1, ");],
[#NormalTok("            ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"df\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok(" chisq.scaled            df pvalue.scaled ");],
[#NormalTok("     1573.608       103.000         0.000 ");],));
]
]
Remember that chi-square values closer to 0 and nonsignificant are desirable. Our chi-square value is very large and statistically significant. However, the model has many degrees of freedom and our sample size is large, so we will not conclude that the model has poor fit on the basis of this index alone. Next we request the RMSEA values, which also conveys the magnitude of discrepancy between the model-based and observed correlation matrices. It makes adjustments based on model complexity (parsimony-adjusted) and has a known sampling distribution so it is possible to compute confidence intervals (CI). We will request scaled fit values because in R they are adjusted for the fact that GAD and PHQ items are ordinal and nonnormally distributed.

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA1, ");],
[#NormalTok("            ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"rmsea.pvalue.scaled\"");#NormalTok(" ))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.067                 0.064                 0.070 ");],
[#NormalTok("  rmsea.pvalue.scaled ");],
[#NormalTok("                0.000 ");],));
]
]
The scaled RMSEA point estimate is .067 with a 90% confidence interval of .064 and .070. The CI suggest there is a high probability the RMSEA is above our pre-specified criterion of .06. So far, our fit indices do not support a conclusion of good fit! Next we request the CFI, TLI, and SRMR values.

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA1, ");],
[#NormalTok("            ");#FunctionTok("c");#NormalTok("(");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"tli.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("cfi.scaled tli.scaled       srmr ");],
[#NormalTok("     0.978      0.974      0.039 ");],));
]
]
Both the scaled CFI and TLI are above .95, supporting a conclusion of good fit. The SRMR value of .039, is well below our cutoff of .08, another piece of information in favor of a conclusion of good fit. However, the mixed results across the five fit indices suggest it would be advisable also to look at the residual correlation matrix to see if there are any large residuals that indicate some correlations from the analysis matrix were not well-reproduced by the analysis.

#block[
#Skylighting(([#FunctionTok("residuals");#NormalTok("(runCFA1)");#SpecialCharTok("$");#NormalTok("cov");],));
#block[
#Skylighting(([#NormalTok("       GAD_1  GAD_2  GAD_3  GAD_4  GAD_5  GAD_6  GAD_7  PHQ_1  PHQ_2  PHQ_3");],
[#NormalTok("GAD_1  0.000                                                               ");],
[#NormalTok("GAD_2  0.015  0.000                                                        ");],
[#NormalTok("GAD_3 -0.001  0.059  0.000                                                 ");],
[#NormalTok("GAD_4  0.006 -0.027 -0.011  0.000                                          ");],
[#NormalTok("GAD_5 -0.029 -0.095 -0.094  0.045  0.000                                   ");],
[#NormalTok("GAD_6 -0.046 -0.063 -0.046  0.011  0.050  0.000                            ");],
[#NormalTok("GAD_7  0.031 -0.004  0.001 -0.044 -0.036 -0.010  0.000                     ");],
[#NormalTok("PHQ_1 -0.012 -0.025 -0.020 -0.018 -0.014  0.030 -0.041  0.000              ");],
[#NormalTok("PHQ_2  0.012  0.024  0.005 -0.023 -0.030 -0.010  0.046  0.062  0.000       ");],
[#NormalTok("PHQ_3  0.003 -0.017 -0.010  0.064  0.013 -0.014 -0.032 -0.040 -0.066  0.000");],
[#NormalTok("PHQ_4 -0.006 -0.049 -0.027  0.051  0.005  0.035 -0.032  0.000 -0.039  0.090");],
[#NormalTok("PHQ_5 -0.024 -0.048 -0.044 -0.006  0.033  0.030 -0.033  0.016 -0.058  0.023");],
[#NormalTok("PHQ_6 -0.008  0.001 -0.010 -0.039  0.008  0.017  0.057 -0.011  0.014 -0.085");],
[#NormalTok("PHQ_7  0.000 -0.042 -0.048  0.024  0.073  0.049 -0.004 -0.013 -0.057 -0.032");],
[#NormalTok("PHQ_8 -0.002 -0.064 -0.048 -0.054  0.137  0.061  0.005 -0.035 -0.058 -0.051");],
[#NormalTok("PHQ_9 -0.024 -0.001 -0.027 -0.058 -0.014 -0.032  0.059  0.012  0.032 -0.018");],
[#NormalTok("       PHQ_4  PHQ_5  PHQ_6  PHQ_7  PHQ_8  PHQ_9");],
[#NormalTok("GAD_1                                          ");],
[#NormalTok("GAD_2                                          ");],
[#NormalTok("GAD_3                                          ");],
[#NormalTok("GAD_4                                          ");],
[#NormalTok("GAD_5                                          ");],
[#NormalTok("GAD_6                                          ");],
[#NormalTok("GAD_7                                          ");],
[#NormalTok("PHQ_1                                          ");],
[#NormalTok("PHQ_2                                          ");],
[#NormalTok("PHQ_3                                          ");],
[#NormalTok("PHQ_4  0.000                                   ");],
[#NormalTok("PHQ_5  0.050  0.000                            ");],
[#NormalTok("PHQ_6 -0.063  0.013  0.000                     ");],
[#NormalTok("PHQ_7 -0.022  0.020  0.022  0.000              ");],
[#NormalTok("PHQ_8 -0.038  0.048 -0.006  0.100  0.000       ");],
[#NormalTok("PHQ_9 -0.048 -0.020  0.086 -0.016 -0.025  0.000");],));
]
]
The residual correlation matrix shows the differences between corresponding elements of the observed analysis matrix and the reproduced matrix. Only one residual correlation is above the .10 cutoff we specified (.137 for the correlation between PHQ\_8 and GAD\_5), and one is at the cutoff (PHQ8 and PHQ7). The fact that almost all correlations in the reproduced matrix were reproduced well by the analysis is additional evidence (along with the CFI, TLI, and SRMR) in favor of the conclusion that our model has adequate fit. Note that our accepting the model is a judgment call that other researchers may disagree with. As researchers, we have to justify our conclusions based on the evidence we have and the standards we set before conducting the analysis. When the evidence is mixed, the decision is not clear-cut.

== Step 4: Address Causes of Inadequate Fit if Appropriate
<step-4-address-causes-of-inadequate-fit-if-appropriate>
Because we concluded that fit was adequate, we will not explore ways to improve fit. We will cover this step in the CFA Part II vignette and resources.

== Step 5: If Fit Criteria are Met, Interpret Parameter Estimates
<step-5-if-fit-criteria-are-met-interpret-parameter-estimates>
Based on the various fit measures, we concluded that our model was plausible. Now we can proceed to examine parameter estimates. Before presenting unstandardized (default) and standardized parameter estimates from #emph[lavaan], the syntax below requests the fit statistics we looked at above. In the output below, the fit information is more visually appealing. It is convenient to request fit and parameter output all at once.

The first thing lavaan reports is how many iterations it took for the model to converge, that is, to find the solution. If the number of iterations is very high, there may be something wrong with the model or data. With 32 iterations, we do not have a problem. DWLS is what lavaan calls the mean and variance-adjusted weighted least squares estimator. Lavaan tells us how many parameters are freely estimated and the number of cases included in the analysis. All this information is useful for confirming that the model statement and data have been read correctly. Next the output reports the chi-square fit index we have already looked at. Some additional information about characteristics of the analysis follow. Then the parameter estimates are presented.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA1, ");],
[#NormalTok("        ");#AttributeTok("fit.measures =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("        ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 32 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        65");],
[],
[#NormalTok("  Number of observations                          3169");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               826.814    1573.608");],
[#NormalTok("  Degrees of freedom                               103         103");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.531");],
[#NormalTok("  Shift parameter                                           15.555");],
[#NormalTok("    simple second-order correction (WLSMV)                        ");],
[],
[#NormalTok("Model Test Baseline Model:");],
[],
[#NormalTok("  Test statistic                            197701.691   67143.207");],
[#NormalTok("  Degrees of freedom                               120         120");],
[#NormalTok("  P-value                                           NA       0.000");],
[#NormalTok("  Scaling correction factor                                  2.948");],
[],
[#NormalTok("User Model versus Baseline Model:");],
[],
[#NormalTok("  Comparative Fit Index (CFI)                    0.996       0.978");],
[#NormalTok("  Tucker-Lewis Index (TLI)                       0.996       0.974");],
[#NormalTok("                                                                  ");],
[#NormalTok("  Robust Comparative Fit Index (CFI)                         0.921");],
[#NormalTok("  Robust Tucker-Lewis Index (TLI)                            0.908");],
[],
[#NormalTok("Root Mean Square Error of Approximation:");],
[],
[#NormalTok("  RMSEA                                          0.047       0.067");],
[#NormalTok("  90 Percent confidence interval - lower         0.044       0.064");],
[#NormalTok("  90 Percent confidence interval - upper         0.050       0.070");],
[#NormalTok("  P-value H_0: RMSEA <= 0.050                    0.944       0.000");],
[#NormalTok("  P-value H_0: RMSEA >= 0.080                    0.000       0.000");],
[#NormalTok("                                                                  ");],
[#NormalTok("  Robust RMSEA                                               0.100");],
[#NormalTok("  90 Percent confidence interval - lower                     0.095");],
[#NormalTok("  90 Percent confidence interval - upper                     0.105");],
[#NormalTok("  P-value H_0: Robust RMSEA <= 0.050                         0.000");],
[#NormalTok("  P-value H_0: Robust RMSEA >= 0.080                         1.000");],
[],
[#NormalTok("Standardized Root Mean Square Residual:");],
[],
[#NormalTok("  SRMR                                           0.039       0.039");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("  GAD =~                                                                ");],
[#NormalTok("    GAD_1             1.000                               0.827    0.827");],
[#NormalTok("    GAD_2             1.090    0.011   98.418    0.000    0.902    0.902");],
[#NormalTok("    GAD_3             1.050    0.011   92.254    0.000    0.868    0.868");],
[#NormalTok("    GAD_4             1.032    0.012   88.945    0.000    0.854    0.854");],
[#NormalTok("    GAD_5             0.911    0.015   58.961    0.000    0.754    0.754");],
[#NormalTok("    GAD_6             0.887    0.014   62.278    0.000    0.734    0.734");],
[#NormalTok("    GAD_7             0.989    0.012   79.366    0.000    0.818    0.818");],
[#NormalTok("  PHQ =~                                                                ");],
[#NormalTok("    PHQ_1             1.000                               0.773    0.773");],
[#NormalTok("    PHQ_2             1.159    0.015   76.112    0.000    0.897    0.897");],
[#NormalTok("    PHQ_3             0.897    0.017   52.087    0.000    0.694    0.694");],
[#NormalTok("    PHQ_4             1.046    0.015   67.610    0.000    0.809    0.809");],
[#NormalTok("    PHQ_5             0.899    0.018   49.141    0.000    0.696    0.696");],
[#NormalTok("    PHQ_6             1.059    0.018   59.493    0.000    0.819    0.819");],
[#NormalTok("    PHQ_7             0.986    0.018   56.209    0.000    0.763    0.763");],
[#NormalTok("    PHQ_8             0.881    0.024   36.621    0.000    0.681    0.681");],
[#NormalTok("    PHQ_9             0.962    0.025   39.167    0.000    0.744    0.744");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("  GAD ~~                                                                ");],
[#NormalTok("    PHQ               0.581    0.011   50.682    0.000    0.907    0.907");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD_1|t1         -0.111    0.022   -4.954    0.000   -0.111   -0.111");],
[#NormalTok("    GAD_1|t2          0.935    0.026   35.699    0.000    0.935    0.935");],
[#NormalTok("    GAD_1|t3          1.381    0.032   43.158    0.000    1.381    1.381");],
[#NormalTok("    GAD_2|t1          0.241    0.023   10.698    0.000    0.241    0.241");],
[#NormalTok("    GAD_2|t2          1.114    0.028   39.656    0.000    1.114    1.114");],
[#NormalTok("    GAD_2|t3          1.622    0.037   43.854    0.000    1.622    1.622");],
[#NormalTok("    GAD_3|t1         -0.026    0.022   -1.154    0.248   -0.026   -0.026");],
[#NormalTok("    GAD_3|t2          0.934    0.026   35.668    0.000    0.934    0.934");],
[#NormalTok("    GAD_3|t3          1.423    0.033   43.447    0.000    1.423    1.423");],
[#NormalTok("    GAD_4|t1         -0.209    0.022   -9.317    0.000   -0.209   -0.209");],
[#NormalTok("    GAD_4|t2          0.755    0.025   30.533    0.000    0.755    0.755");],
[#NormalTok("    GAD_4|t3          1.330    0.031   42.708    0.000    1.330    1.330");],
[#NormalTok("    GAD_5|t1          0.479    0.023   20.635    0.000    0.479    0.479");],
[#NormalTok("    GAD_5|t2          1.262    0.030   41.950    0.000    1.262    1.262");],
[#NormalTok("    GAD_5|t3          1.757    0.041   43.283    0.000    1.757    1.757");],
[#NormalTok("    GAD_6|t1         -0.114    0.022   -5.096    0.000   -0.114   -0.114");],
[#NormalTok("    GAD_6|t2          1.060    0.027   38.589    0.000    1.060    1.060");],
[#NormalTok("    GAD_6|t3          1.668    0.038   43.733    0.000    1.668    1.668");],
[#NormalTok("    GAD_7|t1          0.371    0.023   16.246    0.000    0.371    0.371");],
[#NormalTok("    GAD_7|t2          1.255    0.030   41.862    0.000    1.255    1.255");],
[#NormalTok("    GAD_7|t3          1.681    0.038   43.686    0.000    1.681    1.681");],
[#NormalTok("    PHQ_1|t1          0.017    0.022    0.764    0.445    0.017    0.017");],
[#NormalTok("    PHQ_1|t2          1.154    0.029   40.351    0.000    1.154    1.154");],
[#NormalTok("    PHQ_1|t3          1.640    0.037   43.816    0.000    1.640    1.640");],
[#NormalTok("    PHQ_2|t1          0.306    0.023   13.493    0.000    0.306    0.306");],
[#NormalTok("    PHQ_2|t2          1.257    0.030   41.884    0.000    1.257    1.257");],
[#NormalTok("    PHQ_2|t3          1.765    0.041   43.233    0.000    1.765    1.765");],
[#NormalTok("    PHQ_3|t1         -0.339    0.023  -14.906    0.000   -0.339   -0.339");],
[#NormalTok("    PHQ_3|t2          0.625    0.024   26.119    0.000    0.625    0.625");],
[#NormalTok("    PHQ_3|t3          1.134    0.028   40.007    0.000    1.134    1.134");],
[#NormalTok("    PHQ_4|t1         -0.432    0.023  -18.743    0.000   -0.432   -0.432");],
[#NormalTok("    PHQ_4|t2          0.664    0.024   27.489    0.000    0.664    0.664");],
[#NormalTok("    PHQ_4|t3          1.236    0.030   41.612    0.000    1.236    1.236");],
[#NormalTok("    PHQ_5|t1          0.225    0.022   10.025    0.000    0.225    0.225");],
[#NormalTok("    PHQ_5|t2          1.090    0.028   39.185    0.000    1.090    1.090");],
[#NormalTok("    PHQ_5|t3          1.640    0.037   43.816    0.000    1.640    1.640");],
[#NormalTok("    PHQ_6|t1          0.594    0.024   25.017    0.000    0.594    0.594");],
[#NormalTok("    PHQ_6|t2          1.347    0.031   42.872    0.000    1.347    1.347");],
[#NormalTok("    PHQ_6|t3          1.714    0.039   43.534    0.000    1.714    1.714");],
[#NormalTok("    PHQ_7|t1          0.288    0.023   12.751    0.000    0.288    0.288");],
[#NormalTok("    PHQ_7|t2          1.238    0.030   41.635    0.000    1.238    1.238");],
[#NormalTok("    PHQ_7|t3          1.761    0.041   43.259    0.000    1.761    1.761");],
[#NormalTok("    PHQ_8|t1          0.918    0.026   35.260    0.000    0.918    0.918");],
[#NormalTok("    PHQ_8|t2          1.656    0.038   43.774    0.000    1.656    1.656");],
[#NormalTok("    PHQ_8|t3          2.219    0.060   37.164    0.000    2.219    2.219");],
[#NormalTok("    PHQ_9|t1          1.183    0.029   40.838    0.000    1.183    1.183");],
[#NormalTok("    PHQ_9|t2          1.854    0.044   42.490    0.000    1.854    1.854");],
[#NormalTok("    PHQ_9|t3          2.257    0.062   36.431    0.000    2.257    2.257");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("   .GAD_1             0.315                               0.315    0.315");],
[#NormalTok("   .GAD_2             0.186                               0.186    0.186");],
[#NormalTok("   .GAD_3             0.246                               0.246    0.246");],
[#NormalTok("   .GAD_4             0.271                               0.271    0.271");],
[#NormalTok("   .GAD_5             0.432                               0.432    0.432");],
[#NormalTok("   .GAD_6             0.461                               0.461    0.461");],
[#NormalTok("   .GAD_7             0.330                               0.330    0.330");],
[#NormalTok("   .PHQ_1             0.402                               0.402    0.402");],
[#NormalTok("   .PHQ_2             0.196                               0.196    0.196");],
[#NormalTok("   .PHQ_3             0.519                               0.519    0.519");],
[#NormalTok("   .PHQ_4             0.345                               0.345    0.345");],
[#NormalTok("   .PHQ_5             0.516                               0.516    0.516");],
[#NormalTok("   .PHQ_6             0.329                               0.329    0.329");],
[#NormalTok("   .PHQ_7             0.418                               0.418    0.418");],
[#NormalTok("   .PHQ_8             0.536                               0.536    0.536");],
[#NormalTok("   .PHQ_9             0.446                               0.446    0.446");],
[#NormalTok("    GAD               0.685    0.013   53.325    0.000    1.000    1.000");],
[#NormalTok("    PHQ               0.598    0.016   38.571    0.000    1.000    1.000");],));
]
]
The #emph[Latent Variable] section shows the unstandardized factor loadings in the #emph[Estimate] column. Note that the left column starts with the syntax used to specify a factor: GAD =\~ followed by its indicators. The same is true for the covariance of the two factors: GAD#sub[]PHQ.

Also note that the first item for each factor has a loading of 1.0. The first loading has by default been fixed to 1.0 in order to identify the latent variable. The 1.0 equates the variance of GAD to the #emph[explained] variance of GAD\_1. Without this constraint, there would be infinite options for the parameters of the GAD factor. Imagine trying to quantify the height of an individual without knowing if you were using inches, centimeters, meters, feet, or any other unit; without knowing a unit, there is no way to assign values to levels of the variable. Also note that because the two loadings have been fixed at 1.0--we set the their value to 1.0; by definition they are not estimated. Therefore they do not have standard errors or p values. Items that are used in this way are called "referent" or "marker" indicators. All other loading values are estimated relative to that first item.

The last column of the #emph[Latent Variable] section (std.all) provides fully standardized loadings, meaning scores on both the latent variable and indicators have been standardized to create the estimate. We are used to interpreting the magnitude of standardized loadings, so we will pay special attention to those. (For the computation of the Std.lv, only the latent variables scores were standardized.)

The #emph[Covariances] section presents the unstandardized (covariance) and standardized (correlation) estimates of the relationship between the two latent variables. The correlation of .907 is high enough that we should consider rerunning the model to see if one factor is a viable way to model the data @brown_2015. We will come back to this idea after reviewing the rest of the output.

The #emph[Thresholds] section shows the thresholds that link each item's theoretical underlying normal distribution to its four observed ordinal response categories. Although thresholds are informative, researcher often do not interpret them in single sample CFAs, but they are evaluated in tests of measurement invariance across groups.

#emph[Variances] is the last section of the output. It presents the #emph[residual] variance of each item, that is, the amount of variance in each indicator that is #emph[not] explained by the latent factor. Residual variances are the complement of R^2s. We would like the residual variances to be small. A large residual variance indicates that the indicator is not well explained by the latent variable; therefore it is not a good measure of the latent construct. The values presented range from .186 to .536. There is no strict cutoff for acceptable residual variances, but under .50 is certainly desirable and lower is better. Three of the values are over .50. (Do not confuse the residual variances of individual items with the residual correlations in the residual correlation matrix presented earlier.)

The #emph[Variances] section ends with the variances of the two latent variances. These variances are not residual variances--the two latent variables are not endogenous. Therefore, they are the actual variances of scores on the latent variables. The two variances are statistically significant meaning they capture variation in respondents on the latent constructs. Factor variances almost always are statistically significant but it is important to check. A nonsignificant variance can indicate there is a major misspecification in the model or other data problem @brown_2015.

== Step 6: Consider Next Steps
<step-6-consider-next-steps>
=== Considering a 1-factor Model
<considering-a-1-factor-model>
Given the high correlation between the GAD and PHQ factors (.907), it is a good idea to determine if a 1-factor model is superior . We can do this by specifying and running a 1-factor model and comparing its fit statistics to that of the 2-factor model. The syntax below specifies a 1-factor model called CFAGPmodel2 in which all GAD and PHQ items load on a single latent variable called OneFactorGP First we specify the revised model.

#block[
#Skylighting(([#NormalTok("CFAGPmodel2 ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  OneFactorGP =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + GAD_7 + ");],
[#StringTok("                 PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + PHQ_6 + PHQ_7 + PHQ_8 + ");],
[#StringTok("                 PHQ_9'");],));
]
Then we specify the analysis:

#block[
#Skylighting(([#NormalTok("runCFA2 ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" CFAGPmodel2, ");],
[#NormalTok("          ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("          ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
We'll ask for all the fit indices at once:

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA2, ");],
[#NormalTok("            ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"df\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"pvalue.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"rmsea.pvalue.scaled\"");#NormalTok(",");],
[#NormalTok("              ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"tli.scaled\"");#NormalTok(", ");],
[#NormalTok("              ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         chisq.scaled                    df         pvalue.scaled ");],
[#NormalTok("             2342.687               104.000                 0.000 ");],
[#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.082                 0.080                 0.085 ");],
[#NormalTok("  rmsea.pvalue.scaled            cfi.scaled            tli.scaled ");],
[#NormalTok("                0.000                 0.967                 0.961 ");],
[#NormalTok("                 srmr ");],
[#NormalTok("                0.047 ");],));
]
]
Chi square, the RMSEA, and SRMR became larger (worse), while the CFI, TLI became smaller (worse). The conclusion, however is similar to the 2-factor model--mixed results on these five fit indices.

Out of curiosity, we'll look at the parameter estimates of the 1-factor model. With the use of #emph[fit.measures = FALSE] we can remove most of the fit information from the output.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" runCFA2, ");],
[#NormalTok("        ");#AttributeTok("fit.measures =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("        ");#AttributeTok("standardized=");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 32 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        64");],
[],
[#NormalTok("  Number of observations                          3169");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                              1276.575    2342.687");],
[#NormalTok("  Degrees of freedom                               104         104");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.549");],
[#NormalTok("  Shift parameter                                           17.215");],
[#NormalTok("    simple second-order correction (WLSMV)                        ");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("  OneFactorGP =~                                                        ");],
[#NormalTok("    GAD_1             1.000                               0.812    0.812");],
[#NormalTok("    GAD_2             1.093    0.011   98.004    0.000    0.888    0.888");],
[#NormalTok("    GAD_3             1.053    0.011   91.825    0.000    0.856    0.856");],
[#NormalTok("    GAD_4             1.030    0.012   89.009    0.000    0.837    0.837");],
[#NormalTok("    GAD_5             0.908    0.015   58.840    0.000    0.738    0.738");],
[#NormalTok("    GAD_6             0.883    0.014   62.180    0.000    0.718    0.718");],
[#NormalTok("    GAD_7             0.987    0.012   79.147    0.000    0.802    0.802");],
[#NormalTok("    PHQ_1             0.930    0.014   67.666    0.000    0.756    0.756");],
[#NormalTok("    PHQ_2             1.069    0.012   91.461    0.000    0.869    0.869");],
[#NormalTok("    PHQ_3             0.831    0.015   56.294    0.000    0.675    0.675");],
[#NormalTok("    PHQ_4             0.968    0.012   79.052    0.000    0.787    0.787");],
[#NormalTok("    PHQ_5             0.835    0.017   49.996    0.000    0.678    0.678");],
[#NormalTok("    PHQ_6             0.983    0.014   68.848    0.000    0.799    0.799");],
[#NormalTok("    PHQ_7             0.914    0.014   63.581    0.000    0.743    0.743");],
[#NormalTok("    PHQ_8             0.818    0.021   38.359    0.000    0.665    0.665");],
[#NormalTok("    PHQ_9             0.895    0.022   40.741    0.000    0.727    0.727");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD_1|t1         -0.111    0.022   -4.954    0.000   -0.111   -0.111");],
[#NormalTok("    GAD_1|t2          0.935    0.026   35.699    0.000    0.935    0.935");],
[#NormalTok("    GAD_1|t3          1.381    0.032   43.158    0.000    1.381    1.381");],
[#NormalTok("    GAD_2|t1          0.241    0.023   10.698    0.000    0.241    0.241");],
[#NormalTok("    GAD_2|t2          1.114    0.028   39.656    0.000    1.114    1.114");],
[#NormalTok("    GAD_2|t3          1.622    0.037   43.854    0.000    1.622    1.622");],
[#NormalTok("    GAD_3|t1         -0.026    0.022   -1.154    0.248   -0.026   -0.026");],
[#NormalTok("    GAD_3|t2          0.934    0.026   35.668    0.000    0.934    0.934");],
[#NormalTok("    GAD_3|t3          1.423    0.033   43.447    0.000    1.423    1.423");],
[#NormalTok("    GAD_4|t1         -0.209    0.022   -9.317    0.000   -0.209   -0.209");],
[#NormalTok("    GAD_4|t2          0.755    0.025   30.533    0.000    0.755    0.755");],
[#NormalTok("    GAD_4|t3          1.330    0.031   42.708    0.000    1.330    1.330");],
[#NormalTok("    GAD_5|t1          0.479    0.023   20.635    0.000    0.479    0.479");],
[#NormalTok("    GAD_5|t2          1.262    0.030   41.950    0.000    1.262    1.262");],
[#NormalTok("    GAD_5|t3          1.757    0.041   43.283    0.000    1.757    1.757");],
[#NormalTok("    GAD_6|t1         -0.114    0.022   -5.096    0.000   -0.114   -0.114");],
[#NormalTok("    GAD_6|t2          1.060    0.027   38.589    0.000    1.060    1.060");],
[#NormalTok("    GAD_6|t3          1.668    0.038   43.733    0.000    1.668    1.668");],
[#NormalTok("    GAD_7|t1          0.371    0.023   16.246    0.000    0.371    0.371");],
[#NormalTok("    GAD_7|t2          1.255    0.030   41.862    0.000    1.255    1.255");],
[#NormalTok("    GAD_7|t3          1.681    0.038   43.686    0.000    1.681    1.681");],
[#NormalTok("    PHQ_1|t1          0.017    0.022    0.764    0.445    0.017    0.017");],
[#NormalTok("    PHQ_1|t2          1.154    0.029   40.351    0.000    1.154    1.154");],
[#NormalTok("    PHQ_1|t3          1.640    0.037   43.816    0.000    1.640    1.640");],
[#NormalTok("    PHQ_2|t1          0.306    0.023   13.493    0.000    0.306    0.306");],
[#NormalTok("    PHQ_2|t2          1.257    0.030   41.884    0.000    1.257    1.257");],
[#NormalTok("    PHQ_2|t3          1.765    0.041   43.233    0.000    1.765    1.765");],
[#NormalTok("    PHQ_3|t1         -0.339    0.023  -14.906    0.000   -0.339   -0.339");],
[#NormalTok("    PHQ_3|t2          0.625    0.024   26.119    0.000    0.625    0.625");],
[#NormalTok("    PHQ_3|t3          1.134    0.028   40.007    0.000    1.134    1.134");],
[#NormalTok("    PHQ_4|t1         -0.432    0.023  -18.743    0.000   -0.432   -0.432");],
[#NormalTok("    PHQ_4|t2          0.664    0.024   27.489    0.000    0.664    0.664");],
[#NormalTok("    PHQ_4|t3          1.236    0.030   41.612    0.000    1.236    1.236");],
[#NormalTok("    PHQ_5|t1          0.225    0.022   10.025    0.000    0.225    0.225");],
[#NormalTok("    PHQ_5|t2          1.090    0.028   39.185    0.000    1.090    1.090");],
[#NormalTok("    PHQ_5|t3          1.640    0.037   43.816    0.000    1.640    1.640");],
[#NormalTok("    PHQ_6|t1          0.594    0.024   25.017    0.000    0.594    0.594");],
[#NormalTok("    PHQ_6|t2          1.347    0.031   42.872    0.000    1.347    1.347");],
[#NormalTok("    PHQ_6|t3          1.714    0.039   43.534    0.000    1.714    1.714");],
[#NormalTok("    PHQ_7|t1          0.288    0.023   12.751    0.000    0.288    0.288");],
[#NormalTok("    PHQ_7|t2          1.238    0.030   41.635    0.000    1.238    1.238");],
[#NormalTok("    PHQ_7|t3          1.761    0.041   43.259    0.000    1.761    1.761");],
[#NormalTok("    PHQ_8|t1          0.918    0.026   35.260    0.000    0.918    0.918");],
[#NormalTok("    PHQ_8|t2          1.656    0.038   43.774    0.000    1.656    1.656");],
[#NormalTok("    PHQ_8|t3          2.219    0.060   37.164    0.000    2.219    2.219");],
[#NormalTok("    PHQ_9|t1          1.183    0.029   40.838    0.000    1.183    1.183");],
[#NormalTok("    PHQ_9|t2          1.854    0.044   42.490    0.000    1.854    1.854");],
[#NormalTok("    PHQ_9|t3          2.257    0.062   36.431    0.000    2.257    2.257");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("   .GAD_1             0.340                               0.340    0.340");],
[#NormalTok("   .GAD_2             0.212                               0.212    0.212");],
[#NormalTok("   .GAD_3             0.268                               0.268    0.268");],
[#NormalTok("   .GAD_4             0.300                               0.300    0.300");],
[#NormalTok("   .GAD_5             0.456                               0.456    0.456");],
[#NormalTok("   .GAD_6             0.485                               0.485    0.485");],
[#NormalTok("   .GAD_7             0.356                               0.356    0.356");],
[#NormalTok("   .PHQ_1             0.429                               0.429    0.429");],
[#NormalTok("   .PHQ_2             0.245                               0.245    0.245");],
[#NormalTok("   .PHQ_3             0.544                               0.544    0.544");],
[#NormalTok("   .PHQ_4             0.381                               0.381    0.381");],
[#NormalTok("   .PHQ_5             0.540                               0.540    0.540");],
[#NormalTok("   .PHQ_6             0.362                               0.362    0.362");],
[#NormalTok("   .PHQ_7             0.448                               0.448    0.448");],
[#NormalTok("   .PHQ_8             0.558                               0.558    0.558");],
[#NormalTok("   .PHQ_9             0.471                               0.471    0.471");],
[#NormalTok("    OneFactorGP       0.660    0.013   51.558    0.000    1.000    1.000");],));
]
]
This example demonstrates how the choice of a factor model can be difficult. If we had hypothesized a 1-factor model and run it first, we might have come to the same conclusion as we did with the 2-factor model. Fit was mixed, factor loadings were adequate. In another lesson we will explore two strategies for gaining further understanding of the factor structure of these data: (a) examining possible tweaks to the factor structure, (b) comparing the two models statistically using a chi-square difference test; and (c) evaluating two other more complex factor structures.

== Conclusions
<conclusions>
This large-sample CFA of the GAD-7 and PHQ-9 suggests that each scale performs adequately on its own in a two-factor model, although there is a high correlation between them suggesting, that the two constructs are closely related. The finding is not surprising given the empirical and clinical evidence of comorbidity of the two internalizing mental health condition. We have lingering dissatisfaction about the quality of the model, however. In a subsequent vignette, we will explore additional analyses to help us decide on the best factor structure for these data.

= Confirmatory Factor Analysis - Model Improvement
<confirmatory-factor-analysis---model-improvement>
== Comparing and Improving CFA Models
<comparing-and-improving-cfa-models>
In the CFA 1 vignette we provided an example of a 2-factor CFA model of the GAD-7 and PHQ-9 scales. Although we argued the model had adequate fit, it did not meet all our pre-specified fit criteria; specifically, the scaled chi-square estimate was statistically significant; and the scaled RMSEA point estimate was .067 with a confidence interval of .064 to .070, above our pre-specified cutoff of \< .06. The scaled CFI and TLI, and the SRMR value met our criteria. Consistent with an argument for good fit we saw only one correlation over .10 in the residual matrix (.137 for the correlation between PHQ\_8 and GAD\_5). We noted that the correlation between the two factors was quite high (.907), so we ran a 1-factor model for comparison. The 1-factor model also had mixed fit results; some of which #emph[looked] worse than those for the 2-factor model. The RMSEA values became higher, for example, and instead of one residual correlation above .10, there were four.

In this vignette we examine two CFA modeling strategies. First, we will compare the fit of the 1- and 2-factor models statistically using a chi-square difference test. This analysis will lead to the selection of one of the models. Second, we will examine #emph[modification indices] to see if and how the fit of the selected model can be improved to meet more of our criteria.

Two additional resources for this vignette are #emph[Guidelines for Assessing Model Quality] and #emph[Requesting] and #emph[Using Modification Indices].

== The CFA Process
<the-cfa-process-1>
We walked through six common analysis steps in the CFA 1 vignette. The primary focus of this vignette is Step 4.

- Step 1: Select Variables and Know Your Data
- Step 2: Specify the Model and Analysis Procedures
- Step 3: Run the Model and Assess Model Fit
- Step 4. Address Causes of Inadequate Fit if Appropriate
- Step 5: If Fit Criteria are Met, Interpret Parameter Estimates
- Step 6: Consider Next Steps

== Load Packages and Data File
<load-packages-and-data-file-3>
First we will repeat the Preliminaries to prepare for the new analyses.

=== Load Packages
<load-packages>
In this analysis we will use the #strong[lavaan] package @rosseel_2012 for the analysis.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(lavaan)");],));
]
Next, we read in our comma-separated data file using the #strong[read.csv] function. The #strong[file = "GADPHQnoMV.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that data values are separated by a comma.

=== Load Data File
<load-data-file>
#block[
#Skylighting(([#NormalTok("GADPHQ ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"GADPHQnoMV.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep =");#NormalTok(" ");#StringTok("\",\"");#NormalTok(")");],));
]
== Step 1: Select Variables and Know Your Data
<step-1-select-variables-and-know-your-data>
Because we examined the data in the CFA 1 vignette, all we will do here is take a quick look at the first six rows of the data file. We can see that the data file contains 19 variables. The first 16 variables are the GAD and PHQ items. The last three variables are gender, age, and ID, which we will not be using in the analyses.

#block[
#Skylighting(([#FunctionTok("head");#NormalTok("(GADPHQ)");],));
#block[
#Skylighting(([#NormalTok("  GAD_1 GAD_2 GAD_3 GAD_4 GAD_5 GAD_6 GAD_7 PHQ_1 PHQ_2 PHQ_3 PHQ_4 PHQ_5 PHQ_6");],
[#NormalTok("1     1     0     0     0     3     2     2     0     0     0     1     0     0");],
[#NormalTok("2     0     0     0     0     0     1     0     1     0     0     1     1     0");],
[#NormalTok("3     0     0     0     0     0     1     0     0     0     0     1     0     0");],
[#NormalTok("4     0     0     0     0     0     0     0     1     0     0     0     0     0");],
[#NormalTok("5     0     0     0     0     0     1     0     1     0     1     0     0     0");],
[#NormalTok("6     3     2     1     3     3     1     1     1     1     1     1     0     2");],
[#NormalTok("  PHQ_7 PHQ_8 PHQ_9 gender age ID");],
[#NormalTok("1     0     0     0      1  74  1");],
[#NormalTok("2     0     0     0      1  55  2");],
[#NormalTok("3     0     0     0      2  46  3");],
[#NormalTok("4     0     0     0      1  42  4");],
[#NormalTok("5     0     0     0      2  72  5");],
[#NormalTok("6     1     0     0      2  30  6");],));
]
]
== Step 2: Specify the Model and Analysis Procedures
<step-2-specify-the-model-and-analysis-procedures-1>
First, we create an object containing only the first 16 variables in the GADPHQ data file. The syntax illustrates a more simple way to designate the variables of interest. Rather than naming all the variables it gives the column numbers of the variables to be used. We call the new object MH (for mental health). The MH object will be the data frame that we refer to for the CFA analyses.

#block[
#Skylighting(([#NormalTok("MH ");#OtherTok("<-");#NormalTok(" GADPHQ[,");#DecValTok("1");#SpecialCharTok(":");#DecValTok("16");#NormalTok("]");],));
]
Note that we started with a .csv datafile called #emph[GADPHQnoMV.csv]. When we read the .csv file into R, we shortened the name to #emph[GADPHQ]. We then created a data frame from #emph[GADPHQ] called #emph[MH]. #emph[MH] contains just the 16 factor indicators from GADPHQ that we want to analyze. Going forward we refer to #emph[MH] anytime we need to specify a data file in our syntax.

We are going to compare the fit of the 1-factor and 2-factor models from the CFA 1 vignette statistically to determine which to retain. The 1-factor model's fit statistics and residuals "looked" a little worse than the 2-factor model's values, but we cannot claim they are worse without a #emph[statistical] comparison. We create two model objects named MH1 (the 1-factor model) and MH2 (the 2-factor model).

The 1-factor model:

#block[
#Skylighting(([#NormalTok("MH1 ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  MH1 =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + ");],
[#StringTok("              GAD_7 + PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + ");],
[#StringTok("              PHQ_6 + PHQ_7 + PHQ_8 + PHQ_9'");],));
]
The 2-factor model:

#block[
#Skylighting(([#NormalTok("MH2 ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  GAD =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + GAD_7");],
[#StringTok("  PHQ =~ PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + PHQ_6 + PHQ_7 + ");],
[#StringTok("  PHQ_8 + PHQ_9");],
[#StringTok("  GAD ~~ PHQ '");],));
]
== Step 3: Run the Model and Assess Model Fit
<step-3-run-the-model-and-assess-model-fit-1>
We run the two models to create objects that contain the results of the analyses. We name the objects #strong[runMH1] and #strong[runMH2].

#block[
#Skylighting(([#NormalTok("runMH1 ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" MH1, ");],
[#NormalTok("              ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("              ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],
[],
[#NormalTok("runMH2 ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" MH2, ");],
[#NormalTok("             ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("             ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("             ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("             ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
Because we are doing a chi-square difference test, for now we'll look just for the chi-square statistics for the two models. With the WLSMV estimator, we use the #emph[scaled] chi-square test statistic. The scaled statistic is appropriate with the WLSMV estimator (according to some SEM experts, but not all). The output below is pulled from the full output obtained with this syntax:

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(runMH1, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");#StringTok("\"df.scaled\"");#NormalTok(", ");#StringTok("\"pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok(" chisq.scaled     df.scaled pvalue.scaled ");],
[#NormalTok("     2342.687       104.000         0.000 ");],));
]
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(runMH2, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");#StringTok("\"df.scaled\"");#NormalTok(", ");#StringTok("\"pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok(" chisq.scaled     df.scaled pvalue.scaled ");],
[#NormalTok("     1573.608       103.000         0.000 ");],));
]
]
We are reminded of how high and undesirable the values were for both models! Although the magnitude of chi-square can be high in models with many degrees of freedom and large sample sizes, values in the thousands are never welcome. We know from the CFA 1 vignette that fit indices were mixed for both models. We have two questions, (a) which model currently has the best fit, and (b) can that model be improved with acceptable modifications.

== Step 4. Address Causes of Inadequate Fit if Appropriate (It's appropriate!)
<step-4.-address-causes-of-inadequate-fit-if-appropriate-its-appropriate>
=== 4A. Choosing the Better Model: Difference Testing Based on Chi-square
<a.-choosing-the-better-model-difference-testing-based-on-chi-square>
Before we proceed to the comparison, we need to review some basics about comparing models. The type of testing we will be doing applies to #emph[nested] models. A model is nested in another if it contains the same parameters as the other model #emph[except] one or more of the other's parameters are #emph[not] estimated in the nested model. Many potential paths in a CFA are not estimated. In a 2-factor model, for example, an item usually loads on only one factor; its loading on the other is fixed at 0 (simply by not be drawn in the path diagram or specified in syntax). A nested model has at least one fewer freely estimated parameter than the model in which it is nested; therefore, it also has at least one more degree of freedom. A nested model will always have more degrees of freedom than the model in which it is nested.

- Adding a path --\> Uses one degree of freedom
- Fixing a path --\> Adds one degree of freedom
- When the number of free parameters goes up --\> The number of degrees of freedom goes down

#emph[Parsimony] refers to how simple or complex a model is based on the number of paths that are freely estimated. The principle of parsimony is that a simpler model (one with fewer freely estimated parameters and more degrees of freedom) is preferred over a more complex model. The more paths that are freely estimated in a model, the better the fit will be. But theoretical parsimony is no less important in evaluating a model.

The chi-square measure of fit for a nested model will virtually always be worse (higher) than the chi-square for the model it is nested in. So why do we do a chi-square comparison? The difference test comparison question is not #emph[whether] chi-square goes up when fewer paths are estimated; the question is, is the increase in chi-square statistically significant. If it isn't, the more parsimonious nested model can be retained.

The 2-factor model has 103 degrees of freedom. The 1-factor model has 104 degrees of freedom, so it is possible the 1-factor model is nested in the 2-factor model. We also have to meet the criterion that model 1 has a #emph[subset] of the parameters to be estimated in model 2. Looking at the diagrams below, it is not apparent at first how model 1 could be nested in model 2, however, it is. In path diagram 2, there is a correlation between the two latent factors, GAD and PHQ. As specified, that path will be freely estimated in the analysis. Fixing the path to 1.0, however, makes the two factors perfectly correlated. Even if diagrammed as two factors, it would essentially be a 1-factor model. So, model 1 has a subset of the parameters estimated in model 2; it has everything #emph[except] a freely estimated correlation between the two factors. We can conduct a chi-square difference test to determine if we can retain the more parsimonious model 1 or not.

#figure([
#box(image("OnefactorMH.png"))
], caption: figure.caption(
position: bottom, 
[
Path Diagram 1: 1-Factor CFA Model for GAD-7 and PHQ-9
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)


#figure([
#box(image("TwoFactorMH.png"))
], caption: figure.caption(
position: bottom, 
[
Path Diagram 2: 2-Factor CFA Model for GAD-7 and PHQ-9
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)


If we were using the Maximum Likelihood estimator (for continuous and normal data), we could do a simple calculation of the change in chi-square per change in degrees of freedom and compare it to known value for significant change. (For example, any increase in chi-square greater than 3.84 points for a change of 1 degree of freedom is statistically significant.) However, because we are using the WLSMV estimator, we will use the #strong[lavTestLRT] function from #emph[lavaan], which is designed to handle this situation appropriately. LRT stands for Likelihood Ratio Test.

Now we can run the LRT test. The syntax is simple:

#block[
#Skylighting(([#FunctionTok("as.data.frame");#NormalTok("(");#FunctionTok("lavTestLRT");#NormalTok("(runMH1, runMH2))");],));
#block[
#Skylighting(([#NormalTok("        Df AIC BIC     Chisq Chisq diff     RMSEA Df diff   Pr(>Chisq)");],
[#NormalTok("runMH2 103  NA  NA  826.8139         NA        NA      NA           NA");],
[#NormalTok("runMH1 104  NA  NA 1276.5753    292.133 0.3763107       1 1.705303e-65");],));
]
]
LRT test output includes the degrees of freedom for each model on the left (103 for the 2-factor model and 104 for the 1-factor model). It then presents the #emph[standard] chi-square values for the two models. Above the output, R warns that those standard values were not used for the difference test. The program does not present the scaled values that were actually used. However, the resulting chi-square difference value is the appropriate difference test statistic. The chi-square difference between the two models is 292.1 with a #emph[p] value so small it is presented in scientific notation. Compared to the 2-factor model, the 1-factor model has much worse fit. All of the steps up to here lead to the conclusion that although the 2-factor model is less parsimonious, its fit is far better. It is the model to retain. Now we will proceed to examine whether the fit of the 2-factor model can be improved. The chi-square difference between the two models is 746.9 with 1 degree of freedom, and a p-value of 0.000. The increase in chi-square is statistically significant, so we reject the more parsimonious model 1 and retain model 2 as the better fitting model.

=== 4B. Improving the Fit of the 2-Factor Model Using Modification Indices (MIs)
<b.-improving-the-fit-of-the-2-factor-model-using-modification-indices-mis>
Our question now is: Is it possible to improve the fit of the 2-factor model with acceptable modifications?

Despite the “confirmatory” nature of SEM, researchers are usually willing to consider minor modifications to their models based on results of initial analyses. The most common way of improving a CFA is adding a path between two variables. The more direct and indirect ways two variables are connected in a model, the better their observed covariance can be reproduced. In CFA, additional paths might include a new inter-factor correlation, a secondary loading of a variable on a second factor, or a correlation between the measurement error terms of two indicators. This last type of modification is the most common in CFA.

Modification index output lists individual paths that could be added to a model to reduce chi-square. The information provided includes estimates of how much the additional path would reduce chi-square and the magnitude of the the new path's estimate. MIs do NOT indicate what changes are statistically or theoretically appropriate, and as a rule researchers do not want to make modifications. Therefore, MIs are to be chosen carefully and used sparingly.

There is clear consensus in the SEM literature that the following are best practices when considering MIs @maccallum_1992. The guidelines apply to all types of SEMs, not just CFAs.

+ Do not make modifications if pre-specified fit criteria have been met.
+ Any modification of a model must be theoretically justifiable and statistically sensible. (The justification should be provided when reporting on the SEM analysis.)
+ Modifications must be made one at a time; do not continue making modifications after adequate fit is achieved.
+ Modifications should be minor (e.g., they should not change major hypotheses of a study) and they should not have a major impact on estimates of other parameters in the model.

The cutoff for a statistically significant change in a standard chi-square for one additional path (a change of 1 degree of freedom) is 3.84. The cutoff is based on known characteristics of the chi-square distribution. Reductions in chi-square will also improve other fit indices because it is part of their derivation. Below we'll examine and interpret elements of output from a MI report from R. The interpretation of scaled chi-squares, their differences across models, and critical values uses a different formula. Fortunately, #emph[lavaan] will do the calculations for us.

We will return to the original 2-factor model with the first loading of each factor fixed at 1.0. As a reminder, the fit statistics for this model were mixed as shown from output obtained with the syntax below. There was also one residual correlation over .10 (.137 for the correlation between PHQ\_8 and GAD\_5).

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(runMH2, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");#StringTok("\"df.scaled\"");#NormalTok(", ");#StringTok("\"pvalue.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(",");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"tli.scaled\"");#NormalTok(", ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         chisq.scaled             df.scaled         pvalue.scaled ");],
[#NormalTok("             1573.608               103.000                 0.000 ");],
[#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.067                 0.064                 0.070 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                0.978                 0.974                 0.039 ");],));
]
]
To obtain MIs in #emph[lavaan], we use the #strong[modindices] function. The syntax is simple. #strong[runMH2,] specifies the object with analysis output for the 2-factor model should be used; #strong[minimum = 30,] specified that we only want MIs that reduce chi-square by 30 or more points, and #strong[sort=TRUE] asks for the indices to be listed in descending order. By default, the output would include all paths that would improve chi-square by 3.84 points or more (the cutoff for statistical significance for a change of one degree of freedom). With a starting chi-square of 1573.1, however, a 3.84 reduction would not be helpful. It is also possible to ask for any number of the biggest MIs, for example #strong[maximum.number = 5] will lead to the 5 highest MIs regardless of their values.

#block[
#Skylighting(([#FunctionTok("modindices");#NormalTok("(runMH2, ");#AttributeTok("minimum =");#NormalTok(" ");#DecValTok("30");#NormalTok(", ");#AttributeTok("sort =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",  )");],));
#block[
#Skylighting(([#NormalTok("      lhs op   rhs      mi    epc sepc.lv sepc.all sepc.nox");],
[#NormalTok("149 GAD_2 ~~ GAD_3 127.044  0.113   0.113    0.527    0.527");],
[#NormalTok("233 PHQ_3 ~~ PHQ_4  75.740  0.116   0.116    0.275    0.275");],
[#NormalTok("197 GAD_5 ~~ PHQ_8  55.706  0.152   0.152    0.316    0.316");],
[#NormalTok("218 PHQ_1 ~~ PHQ_2  46.937  0.089   0.089    0.316    0.316");],
[#NormalTok("151 GAD_2 ~~ GAD_5  36.666 -0.110  -0.110   -0.389   -0.389");],
[#NormalTok("251 PHQ_7 ~~ PHQ_8  34.750  0.116   0.116    0.244    0.244");],
[#NormalTok("164 GAD_3 ~~ GAD_5  34.538 -0.108  -0.108   -0.330   -0.330");],
[#NormalTok("129   PHQ =~ GAD_3  30.356 -0.386  -0.298   -0.298   -0.298");],));
]
]
The table indicates there are eight modifications that could reduce chi-square by 30 or more points. The paths being recommended are presented in the format of the model specification syntax: e.g., #strong[GAD\_2 #sub[] GAD\_3]. The column heading #strong[lhs] refers to the variable on the “left-hand side” of the relationship; #strong[rhs] stands for the variable on the right-hand side. #strong[op] stands for #strong[operator]\; in the case of CFA, the operators are #strong[\=\~] for a factor measured by an indicator, and #strong[#sub[]] for a correlation between factors or between the error terms of indicators and #strong[mi] is the actual modification index ----- the expected change in chi-square if the path were added. #emph[lavaan] also indicates the expected parameter change, #strong[epc]. In the original model the suggested paths were all fixed at 0 (because they were not specified), So the #strong[epc] simply indicates what the path estimate would be if included in the model. The #strong[epc] column lists unstandardized estimates. The next three columns list three different versions of standardized expected estimates. We will use the #strong[sepc.all] column, which contains fully standardized values.

The first MI refers to a correlation between GAD\_2 AND GAD\_3. According to the table, adding the correlation to the model would reduce chi-square by 127 points. Unfortunately, the 127 points refers to a reduction in the #emph[standard] chi-square of the model, not the scale chi-square. Adding the path #emph[will] lead to a significant reduction in chi-square, but the change is not likely to be 127 points. The actual parameter change from adding the path is also likely to differ from the .527 in the table. However, it #emph[is] true that adding the parameter will reduce chi square significantly. If we decide to free the parameter and rerun the model, output from the new analysis will provide the appropriate information about the change in scaled chi-square and the path estimate.

Indicators of latent variables are endogenous variables, which means the actual variables themselves cannot be correlated with each other. The suggested correlation is between the #emph[variances of error terms of the two indicators]. Error terms represent variance in indicators that is not explained by their factors. Correlated error variances indicate that there is some common cause of the two variables' unexplained variance. Their scores, for example, could in part be explained by an overarching mental health phenomenon that is distinct from anxiety or depression.

Can we justify adding the correlation to the 2-factor model? The GAD survey asks respondents to indicate the frequency of seven anxiety symptoms over the past two weeks. GAD\_2 and GAD\_3 are the following two items:

- GAD\_2: Inability to stop or control worrying
- GAD\_3: Worrying too much about different things

The items clearly demonstrate another possible cause of a correlation between their error terms; they both contain the word #emph[worrying.] Perhaps the word #emph[worrying] causes a reaction in respondents that is not fully explained by their anxiety; or perhaps the word is interpreted in unintended ways by some respondents. The statistics do not provide substantive insights into error variance, however, the similarity in wording across the two items is a good example of a generally accepted rationale for allowing the modification.

Let's see what happens if we make the modification. First, we'll make a new model object with the additional path. The last line of the syntax below adds the correlation. We have changed the name of the model to MH2a to avoid overwriting the original model 2 object (MH2).

#block[
#Skylighting(([#NormalTok("MH2a ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  GAD =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + GAD_7");],
[#StringTok("  PHQ =~ PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + PHQ_6 + PHQ_7 + PHQ_8 + PHQ_9");],
[#StringTok("  GAD ~~ PHQ");],
[#StringTok("  GAD_2 ~~ GAD_3 '");],));
]
Then we run the new model.

#block[
#Skylighting(([#NormalTok("runMH2a ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" MH2a, ");],
[#NormalTok("          ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("          ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
The selected output below shows that the scaled chi-square has dropped 221 points, from 1573.6 to 1352.2. The fully standardized correlation estimate is .417. Neither of the obtained values match what the MI table told us, but the scaled chi-square and correlation values below are correct.

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(runMH2a, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");#StringTok("\"df.scaled\"");#NormalTok(", ");#StringTok("\"pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok(" chisq.scaled     df.scaled pvalue.scaled ");],
[#NormalTok("     1352.196       102.000         0.000 ");],));
]
]
We can check the other fit indices we are using to see if we now have met more of our criteria.

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(runMH2a, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"tli.scaled\"");#NormalTok(", ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.062                 0.059                 0.065 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                0.981                 0.978                 0.037 ");],));
]
]
Indeed the new fit indices are superior to the those shown earlier for the original model without the correlated error. The RMSEA point estimate has dropped from .067 to .062 and its upper CI is now .065 instead of .070. CFI increased from .978 to .981; TLI has increased from .974 to .978. And the SRMR has dropped from .039 to .037. A look at the residuals (not shown) reveals that there is still one residual over .10, but it has dropped from .137 to .132. We can say we are satisfied with this model.

We have decided to retain the above model with just one modification. But out of curiosity, we will examine the set of modification indices generated from this new model and consider if any of them can be justified.

#block[
#Skylighting(([#FunctionTok("modindices");#NormalTok("(runMH2a, ");#AttributeTok("minimum =");#NormalTok(" ");#DecValTok("30");#NormalTok(", ");#AttributeTok("sort =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",  )");],));
#block[
#Skylighting(([#NormalTok("      lhs op   rhs     mi   epc sepc.lv sepc.all sepc.nox");],
[#NormalTok("233 PHQ_3 ~~ PHQ_4 76.480 0.117   0.117    0.275    0.275");],
[#NormalTok("197 GAD_5 ~~ PHQ_8 51.723 0.147   0.147    0.306    0.306");],
[#NormalTok("218 PHQ_1 ~~ PHQ_2 46.108 0.088   0.088    0.315    0.315");],
[#NormalTok("251 PHQ_7 ~~ PHQ_8 34.995 0.116   0.116    0.245    0.245");],));
]
]
After adding a correlated error between GAD\_2 and GAD\_3, there are four remaining MIs over 30. For demonstration purposes, we'll consider whether or not each suggestion could be justified.

The highest MI is for a correlated error between PHQ3 and PHQ4. The items on the scale are:

- PHQ3: Trouble falling or staying asleep, or sleeping too much
- PHQ4: Feeling tired or having little energy

We could also make an argument for allowing this parameter to be freely estimated because they tap into related concepts. Whatever factors might bias responses to one of the items might also cause error in the other.

The second suggestion is for a correlated error between GAD\_5 and PHQ\_8. The two items are:

- GAD\_5: Being restless
- PHQ\_8: Moving or speaking so slowly that other people could have noticed? Or the opposite---being so fidgety or restless that you have been moving around a lot more than usual

Despite the vocabulary similarity that could justify this correlation, it is statistically and theoretically undesirable to correlate error terms across factors. We would not choose to make this modification.

The third MI is for a correlation between PHQ\_1 and PHQ\_2. The items are:

- PHQ\_1 Little interest or pleasure in doing things
- PHQ\_2 Feeling down, depressed, or hopeless

These two items tap into a common affective aspect of depression symptomatology, so an argument #emph[could] be made for correlating them. On the other hand, interest and sadness are not the same thing. In addition, referring to the broader similarity could apply to multiple other pairs of items on the scale. It would be better to avoid the modification and its broad justification.

The last MI suggests allowing a correlated error between PHQ\_7 and PHQ\_8. The two items are:

- PHQ\_7: Trouble concentrating on things, such as reading the newspaper or watching television
- PHQ\_8: Moving or speaking so slowly that other people could have noticed? Or the opposite---being so fidgety or restless that you have been moving around a lot more than usual

This MI provides an example of modification that would be logically difficult to justify. It should not be considered as a viable option.

== Conclusion
<conclusion>
The many decision-points in the CFA processes we have reviewed underscore how researchers need to respect methodological guidelines and apply theoretical wisdom in scale development. Building the validity argument requires careful attention to both. It is the researchers' responsibility to follow best practices, fully report procedures and decisions made, and accept that sometimes measurement models aren't perfect.

#block[
#Skylighting(([#NormalTok("MH2b ");#OtherTok("<-");#NormalTok(" ");#StringTok("'");],
[#StringTok("  GAD =~ GAD_1 + GAD_2 + GAD_3 + GAD_4 + GAD_5 + GAD_6 + GAD_7");],
[#StringTok("  PHQ =~ PHQ_1 + PHQ_2 + PHQ_3 + PHQ_4 + PHQ_5 + PHQ_6 + PHQ_7 + PHQ_8 + PHQ_9");],
[#StringTok("  GAD ~~ PHQ");],
[#StringTok("  GAD_2 ~~ GAD_3 ");],
[#StringTok("  PHQ_3 ~~ PHQ_4'");],
[],
[#NormalTok("runMH2b ");#OtherTok("=");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" MH2b, ");],
[#NormalTok("          ");#AttributeTok("data =");#NormalTok(" GADPHQ, ");],
[#NormalTok("          ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("          ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
#block[
#Skylighting(([#FunctionTok("modindices");#NormalTok("(runMH2b, ");#AttributeTok("minimum =");#NormalTok(" ");#DecValTok("30");#NormalTok(", ");#AttributeTok("sort =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",  )");],));
#block[
#Skylighting(([#NormalTok("      lhs op   rhs     mi   epc sepc.lv sepc.all sepc.nox");],
[#NormalTok("198 GAD_5 ~~ PHQ_8 49.743 0.144   0.144    0.300    0.300");],
[#NormalTok("219 PHQ_1 ~~ PHQ_2 45.229 0.087   0.087    0.313    0.313");],
[#NormalTok("251 PHQ_7 ~~ PHQ_8 34.556 0.115   0.115    0.244    0.244");],
[#NormalTok("182 GAD_4 ~~ PHQ_3 33.822 0.084   0.084    0.222    0.222");],));
]
]
= Measurement Invariance
<measurement-invariance>
== Introduction
<introduction-5>
Measurement invariance is an extension of CFA that examines the extent to which a scale performs equivalently across two or more groups. In building a validity argument for the use of scores from a measure, we must provide evidence that scores obtained mean the same thing across different respondent groups. “Meaning the same thing” means that members of different groups who experience or possess the same level of the measured latent construct have the same scores on the measure (and vice versa). When scores across groups do not reflect the same level of a latent variable, comparisons of scores and how they relate to scores on other constructs may be inaccurate, misleading, and harmful. Therefore, invariance testing is essential.

Scales that are #emph[invariant] or #emph[equivalent] across groups have the same factor structure and statistically similar factor loadings and thresholds. The opposite of #emph[invariance] is the awkward term #emph[non-invariance].

=== Levels of Measurement Invariance for Ordinal Data
<levels-of-measurement-invariance-for-ordinal-data>
From #cite(<dimitrov_2010>, form: "prose") we have the following definitions of four levels of invariance for ordinal data:

+ Configural Invariance: The same number of factors and indicators and the same pattern of loadings apply across respondent groups.
+ Metric or Weak Invariance: In addition to configural invariance, the groups have invariant factor loadings.
+ Scalar or Strong Invariance: In addition to configural and metric invariance, the groups have invariant thresholds.
+ Strict or Uniqueness Invariance: In addition to configural, metric, and scalar invariance, the residual variances of items or scale factors are invariant. Strict invariance does NOT have to be demonstrated to claim measurement invariance.

Recent guidelines have suggested testing threshold invariance after configural invariance @svetina_2020 instead of metric invariance, which has been a more traditional second step in the process @dimitrov_2010@vandenberg_2000. With this approach, threshold invariance would replace metric invariance in the second step of the process. Regardless of whether loadings or thresholds are tested by themselves in the second step, they are tested together in the scalar test. There is consensus that for most social science purposes, scalar invariance is adequate for comparing scores across groups. However, recommendations for all aspects of testing measurement invariance continue to emerge, from steps and fit indices, to acceptable levels of non-invariance, power, and estimation procedures.

Another distinction is made between #emph[full] and #emph[partial] invariance. Full invariance occurs when all measurement parameters are invariant across groups. Partial invariance means that some parameters are invariant across groups, but not all. Small numbers of non-invariant parameters may be acceptable, but there is no consensus on what the limit should be. The threat to valid scores may depend on factors beyond the percentage of non-invariant parameters, for example, the magnitude of the non-invariance and the importance of the non-invariant parameters to the construct being measured.

== The Measurement Invariance Testing Process
<the-measurement-invariance-testing-process>
We will follow a sequence of invariance testing recommended in a 2020 article in the Journal #emph[Structural Equation Modeling] @svetina_2020. We will start with configural invariance (same factor pattern across groups), proceed to threshold invariance (thresholds constrained), and then scalar invariance (thresholds and loadings constrained).

There are two analysis matrices in a 2-group invariance analysis, the polychoric correlation matrix of observed variables for each group. This situation leads to additional identification requirements that can be tedious to specify with syntax. Lavaan has syntax shortcuts that simplify the task. Note that the task of testing invariance is simplest when (a) only two groups are being compared, and (b) when only one factor is tested at a time.

- Step 1: Select Variables and Know Your Data
- Step 2: Specify the Model and Analysis Procedures
- Step 3: Run the Model Separately in Each Group to Establish Good Fit and Configural Invariance
- Step 4: Test Threshold Invariance; If Full Invariance is Not Obtained, Test Partial Invariance
- Step 5: Test Scalar Invariance; If Full Invariance is Not Obtained, Test Partial Invariance
- Step 6: Consider Next Steps

=== Load Packages and Data File
<load-packages-and-data-file-4>
#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(lavaan)");],
[#FunctionTok("library");#NormalTok("(semTools)");],));
]
Next, we read in our comma-separated data file using the #strong[read.csv] function. The #strong[file = "GADforMI.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that data values are separated by a comma. We are creating a datafile object called #emph[GADdata] that will be referred to in later syntax. The #strong[head(GADdata)] function displays the first six rows of the data file so we can confirm the data are being read correctly.

#block[
#Skylighting(([#NormalTok("GADdata ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#StringTok("\"GADforMI.csv\"");#NormalTok(", ");],
[#NormalTok("           ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#FunctionTok("head");#NormalTok("(GADdata)");],));
#block[
#Skylighting(([#NormalTok("  GAD1 GAD2 GAD3 GAD4 GAD5 GAD6 GAD7 gender age agegroup");],
[#NormalTok("1    1    0    0    0    3    2    2   male  74        1");],
[#NormalTok("2    0    0    0    0    0    1    0   male  55        1");],
[#NormalTok("3    0    0    0    0    0    0    0   male  42        1");],
[#NormalTok("4    0    0    0    0    0    1    1   male  56        1");],
[#NormalTok("5    0    0    0    0    0    1    0   male  80        1");],
[#NormalTok("6    0    0    0    0    1    1    0   male  72        1");],));
]
]
We can see that the dataset includes the seven GAD items (GAD1-GAD7), a gender variable and a continuous age variable.

=== Create a Table to Display results
<create-a-table-to-display-results>
An additional preliminary task is creating a table to display the information we will want to compare across models. This comparison table is a useful option provided by R. We request an empty table with 5 rows and 6 columns and will fill the rows with results as we go. The column names are the fit indices to be compared, and the row names are the models we will be testing. (There are three required models to test, so a minimum of 3 rows; we added two additional rows just in case we encounter partial invariance.)

#block[
#Skylighting(([#NormalTok("all.results");#OtherTok("<-");#FunctionTok("matrix");#NormalTok("(");#ConstantTok("NA");#NormalTok(", ");#AttributeTok("ncol =");#NormalTok(" ");#DecValTok("8");#NormalTok(", ");#AttributeTok("nrow=");#DecValTok("5");#NormalTok(")");],
[#NormalTok("column.names");#OtherTok("<-");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok(" )");],
[#NormalTok("row.names");#OtherTok("<-");#FunctionTok("c");#NormalTok("(");#StringTok("\"baseline\"");#NormalTok(", ");#StringTok("\"threshold\"");#NormalTok(", ");#StringTok("\"scalar\"");#NormalTok(", ");#StringTok("\"partial1\"");#NormalTok(", ");#StringTok("\"partial2\"");#NormalTok(")");],
[#FunctionTok("colnames");#NormalTok("(all.results)");#OtherTok("<-");#NormalTok("column.names");],
[#FunctionTok("rownames");#NormalTok("(all.results)");#OtherTok("<-");#NormalTok("row.names");],));
]
== Step 1: Select Variables
<step-1-select-variables>
The datafile includes the following GAD variables and response options. We examined the items in the CFA chapters, so this is just a reminder of the items and response options.

Over the last 2 weeks, how often have you been bothered by the following problems?

+ Feeling nervous, anxious or on edge
+ Not being able to stop or control worrying
+ Worrying too much about different things
+ Trouble relaxing
+ Being so restless that it is hard to sit still
+ Becoming easily annoyed or irritable
+ Feeling afraid as if something awful might happen

Response options are: #emph[Not at all] (0), #emph[Several days] (1), #emph[More than half the days] (2), and #emph[Nearly every day] (3).

== Step 2: Specify the Model and Analysis Procedures
<step-2-specify-the-model-and-analysis-procedures-2>
Below, we specify the scale we will be testing for invariance across gender. We are starting with the final GAD model obtained in the CFA 2 vignette. That model included a correlation between the error terms for GAD2 and GAD3 in order to achieve acceptable fit.

#block[
#Skylighting(([#NormalTok("GADscale ");#OtherTok("<-");#NormalTok(" ");#StringTok("'ANX =~ GAD1 + GAD2 + GAD3 + GAD4 + GAD5 +GAD6 + GAD7");],
[#StringTok("GAD2 ~~ GAD3 '");],));
]
== Step 3: Run the Model Separately in Each Group to Establish  Good Fit and Configural Invariance
<step-3-run-the-model-separately-in-each-group-to-establish-good-fit-and-configural-invariance>
The syntax below refers to the #strong[GADscale] object just created, the data file, and the ordinal nature of our data. We create an object called #strong[baseline], in which the scale is analyzed separately for each group, that is, with no constraints across groups. The #strong[measEq.syntax] function indicates this is a measurement invariance test; #strong[configural.model] indicates which level of invariance to be tested. As usual, we indicate the scale (GADscale), the datafile (GADdata), and that the data are ordinal. Technical information about how the residuals part of the model is estimated is given with the #strong[parameterization] command; we are using the default #strong[delta].

#strong[ID.fac] tells R to identify the GAD factor by standardizing its variance (instead of fixing a factor loading to 1.0). Using this method allows us to examine all factor loadings across groups. In addition to the factor identification issue we are familiar with, invariance testing across groups requires other identification settings. #strong[ID.cat = "Wu.Estabrook.2016"] is a #emph[lavaan] syntax shortcut. By referring to this 2016 article by Wu and Estabrook @wu_2016, in conjunction with the #strong[group.equal] argument below, we let R know how to establish the identification of the model. In the syntax below, we also tell R that "gender" is the grouping variable. (male, female). The last line indicates that we want to evaluate configural invariance at this step.

#block[
#Skylighting(([#NormalTok("baseline ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("measEq.syntax");#NormalTok("(");#AttributeTok("configural.model =");#NormalTok(" GADscale,");],
[#NormalTok("                          ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.fac =");#NormalTok(" ");#StringTok("\"std.lv\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.cat =");#NormalTok(" ");#StringTok("\"Wu.Estabrook.2016\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group.equal =");#NormalTok(" ");#StringTok("\"configural\"");#NormalTok(")");],));
]
#emph[lavaan] needs the results of the baseline model analysis in a string format for later comparisons to other models. The following syntax converts the baseline model results into the necessary format. We do not see any output from this syntax, but the results are stored in the #strong[model.baseline] object for later use.

#block[
#Skylighting(([#NormalTok("model.baseline ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.character");#NormalTok("(baseline)");],));
]
Now we run/fit the baseline model.

#block[
#Skylighting(([#NormalTok("fit.baseline ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(model.baseline, ");],
[#NormalTok("                    ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                    ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(", ");],
[#NormalTok("                    ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");],));
]
We obtain the baseline model's output. Our goal at this step is to have male and female models with acceptable fit and the same factor pattern.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(fit.baseline)");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 25 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        58");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               125.092     287.572");],
[#NormalTok("  Degrees of freedom                                26          26");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.438");],
[#NormalTok("  Shift parameter                                            2.076");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       126.414     126.414");],
[#NormalTok("    female                                     161.158     161.158");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.013   64.010    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.884    0.012   76.791    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.846    0.013   66.324    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.012   72.681    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.697    0.022   31.937    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.697    0.019   36.647    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.836    0.015   55.878    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.099    0.014    7.167    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.130    0.035    3.729    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.160    0.045   26.005    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.552    0.055   28.206    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.394    0.036   11.050    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.218    0.046   26.586    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.703    0.061   28.017    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.101    0.035    2.901    0.004");],
[#NormalTok("    GAD3| (GAD3.2)    1.078    0.043   25.032    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.578    0.056   28.212    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.041    0.035   -1.188    0.235");],
[#NormalTok("    GAD4| (GAD4.2)    0.888    0.040   22.149    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.497    0.053   28.136    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.557    0.037   15.186    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.457    0.052   28.038    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.931    0.072   26.769    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.116    0.035   -3.343    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.142    0.044   25.801    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.754    0.063   27.832    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.553    0.037   15.078    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.364    0.049   27.648    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.800    0.065   27.615    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.300                           ");],
[#NormalTok("   .GAD2              0.219                           ");],
[#NormalTok("   .GAD3              0.285                           ");],
[#NormalTok("   .GAD4              0.245                           ");],
[#NormalTok("   .GAD5              0.514                           ");],
[#NormalTok("   .GAD6              0.514                           ");],
[#NormalTok("   .GAD7              0.301                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.843    0.010   86.116    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.863    0.010   89.157    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.832    0.010   79.734    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.849    0.010   88.876    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.755    0.015   51.566    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.729    0.014   53.166    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.804    0.012   68.682    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.115    0.012    9.321    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)   -0.273    0.029   -9.518    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    0.806    0.032   25.291    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.278    0.038   33.227    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.142    0.028    5.022    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.059    0.035   30.403    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.568    0.045   34.601    0.000");],
[#NormalTok("    GAD3| (GAD3.1)   -0.098    0.028   -3.446    0.001");],
[#NormalTok("    GAD3| (GAD3.2)    0.858    0.032   26.493    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.345    0.040   33.777    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.323    0.029  -11.222    0.000");],
[#NormalTok("    GAD4| (GAD4.2)    0.670    0.031   21.839    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.231    0.038   32.745    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.430    0.029   14.708    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.148    0.036   31.734    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.672    0.049   34.461    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.105    0.028   -3.717    0.000");],
[#NormalTok("    GAD6| (GAD6.2)    1.009    0.034   29.546    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.613    0.047   34.579    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.254    0.029    8.890    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.191    0.037   32.286    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.609    0.047   34.584    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.290                           ");],
[#NormalTok("   .GAD2              0.255                           ");],
[#NormalTok("   .GAD3              0.308                           ");],
[#NormalTok("   .GAD4              0.279                           ");],
[#NormalTok("   .GAD5              0.431                           ");],
[#NormalTok("   .GAD6              0.469                           ");],
[#NormalTok("   .GAD7              0.354                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],));
]
]
The summary output starts with information about the model, including the number of observations and the estimator used. Then we see chi-square fit information for the overall model. (Remember, the #emph[scaled] "Test Statistic" is the chi-square we use with ordinal data.) R also gives us the chi-square statistic for each group. The model appears to fit the data better for males because their chi-square (126.414) is lower than the value for females (161.158). The two values add up to the overal chi-square of 287.572.

Output for an invariance model will have a section for each group (males and females in our analysis). When reviewing parameter estimates after each step in the measurement invariance sequence, it is essential to confirm that equality constraints have been applied as expected. For the configural model, we expect factor loadings and thresholds to be different across the two groups. A quick look at the output shows the first two loadings for males are .836 and .884. The corresponding values for females are .843 and .863, so it is clear loadings for the two groups were treated as we expected. The same is true for the thresholds; the three thresholds for GAD1 are .130, 1.160, and 1.552 for males, and -0.273, .806, and 1.278 for females. The output reveals that item (error) variances and the correlation between GAD2 and GAD3 are also different for the two groups.

We can also confirm that, as requested, all loadings were estimated and the factor variance was fixed at 1.0. In the #emph[Variance] section, the estimate for ANX (factor 1) is 1.00. The parameter also has a label: p.1\_ (for phi 1).

Reviewing the actual estimates, we can confirm that loadings for each group are adequate and residual variances (under ANX in the #emph[Variances] section) are close to or under .50 (not required but good to see).

To obtain fit indices for the model, we will tell R to fill in the first row of the comparison table we are building, and then present the table. The #strong[fitmeasures] part of the syntax below extracts the fit indices; #emph[digits=3] rounds the results to three decimal places. The next syntax chunk displays the table. Note, that #strong[options(scipen =999)] is a separate command that tells R to avoid using scientific notation in the output, which makes p values easier to read. This is a global option that is helpful as we get into output involving p values.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("scipen =");#NormalTok(" ");#DecValTok("999");#NormalTok(")");],
[#NormalTok("all.results[");#DecValTok("1");#NormalTok(",]");#OtherTok("<-");#FunctionTok("round");#NormalTok("(");#FunctionTok("data.matrix");#NormalTok("(");#FunctionTok("fitmeasures");#NormalTok("(fit.baseline,");],
[#NormalTok("                ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok("))),");],
[#NormalTok("                 ");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],));
]
Examine the table.

#block[
#Skylighting(([#NormalTok("all.results");],));
#block[
#Skylighting(([#NormalTok("          chisq.scaled df pvalue rmsea.scaled rmsea.ci.lower.scaled");],
[#NormalTok("baseline       287.572 26     NA        0.078                  0.07");],
[#NormalTok("threshold           NA NA     NA           NA                    NA");],
[#NormalTok("scalar              NA NA     NA           NA                    NA");],
[#NormalTok("partial1            NA NA     NA           NA                    NA");],
[#NormalTok("partial2            NA NA     NA           NA                    NA");],
[#NormalTok("          rmsea.ci.upper.scaled cfi.scaled tli.scaled");],
[#NormalTok("baseline                  0.087      0.993      0.988");],
[#NormalTok("threshold                    NA         NA         NA");],
[#NormalTok("scalar                       NA         NA         NA");],
[#NormalTok("partial1                     NA         NA         NA");],
[#NormalTok("partial2                     NA         NA         NA");],));
]
]
The first row of the comparison table now contains the scaled fit statistics for the configural (baseline) model. Note that although the model was run separately for each group, the fit measures apply to the two-group model as a whole. The RMSEA point estimate and upper confidence bound are above our criterion of .06, but the CFI and TLI are well above our criterion of .95 @west_2023. Also, we deemed the baseline model adequate for the combined group in the CFA 2 vignette based in part on consistently low correlation residuals. Therefore we will move on to the test of threshold invariance.

== Step 4: Test Threshold Invariance; If Full Invariance is Not  Obtained, Test Partial Invariance
<step-4-test-threshold-invariance-if-full-invariance-is-not-obtained-test-partial-invariance>
We change the model name to "thresholds" and add a #strong[group.equal] line to the end of the syntax.

#block[
#Skylighting(([#NormalTok("thresholds ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("measEq.syntax");#NormalTok("(");#AttributeTok("configural.model =");#NormalTok(" GADscale,");],
[#NormalTok("                            ");#AttributeTok("data =");#NormalTok(" GADdata,");],
[#NormalTok("                            ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                            ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(",");],
[#NormalTok("                            ");#AttributeTok("ID.fac =");#NormalTok(" ");#StringTok("\"std.lv\"");#NormalTok(",");],
[#NormalTok("                            ");#AttributeTok("ID.cat =");#NormalTok(" ");#StringTok("\"Wu.Estabrook.2016\"");#NormalTok(",");],
[#NormalTok("                            ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(",");],
[#NormalTok("                            ");#AttributeTok("group.equal =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"thresholds\"");#NormalTok("))");],));
]
#block[
#Skylighting(([#NormalTok("model.thresholds ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.character");#NormalTok("(thresholds)");],));
]
We run the model.

#block[
#Skylighting(([#NormalTok("fit.thresholds ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(model.thresholds, ");],
[#NormalTok("                      ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                      ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(", ");],
[#NormalTok("                      ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");],));
]
We request the output.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(fit.thresholds)");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 72 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        72");],
[#NormalTok("  Number of equality constraints                    21");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               128.302     302.050");],
[#NormalTok("  Degrees of freedom                                33          33");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.429");],
[#NormalTok("  Shift parameter                                            2.632");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       134.249     134.249");],
[#NormalTok("    female                                     167.801     167.801");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.013   64.010    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.884    0.012   76.791    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.846    0.013   66.324    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.012   72.681    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.697    0.022   31.937    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.697    0.019   36.647    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.836    0.015   55.878    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.099    0.014    7.167    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.035    3.821    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.042   27.383    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.053   29.741    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.392    0.036   11.005    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.225    0.043   28.640    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.696    0.057   29.573    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.101    0.035    2.902    0.004");],
[#NormalTok("    GAD3| (GAD3.2)    1.078    0.040   26.805    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.577    0.053   29.796    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.047    0.035   -1.346    0.178");],
[#NormalTok("    GAD4| (GAD4.2)    0.908    0.037   24.425    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.475    0.050   29.556    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.369    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.549    0.037   14.970    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.383    0.046   29.814    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.778    0.061   29.201    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.300                           ");],
[#NormalTok("   .GAD2              0.219                           ");],
[#NormalTok("   .GAD3              0.285                           ");],
[#NormalTok("   .GAD4              0.245                           ");],
[#NormalTok("   .GAD5              0.514                           ");],
[#NormalTok("   .GAD6              0.514                           ");],
[#NormalTok("   .GAD7              0.301                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.783    0.039   20.079    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.787    0.045   17.493    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.852    0.043   19.625    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.828    0.039   21.182    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.868    0.058   14.853    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.804    0.040   20.028    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.724    0.046   15.793    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.107    0.014    7.626    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.388    0.040    9.655    0.000");],
[#NormalTok("   .GAD2    (n.2.)    0.262    0.047    5.576    0.000");],
[#NormalTok("   .GAD3    (n.3.)    0.200    0.043    4.620    0.000");],
[#NormalTok("   .GAD4    (n.4.)    0.265    0.040    6.623    0.000");],
[#NormalTok("   .GAD5    (n.5.)    0.076    0.065    1.161    0.246");],
[#NormalTok("   .GAD6    (n.6.)    0.005    0.045    0.115    0.909");],
[#NormalTok("   .GAD7    (n.7.)    0.318    0.051    6.269    0.000");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.035    3.821    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.042   27.383    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.053   29.741    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.392    0.036   11.005    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.225    0.043   28.640    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.696    0.057   29.573    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.101    0.035    2.902    0.004");],
[#NormalTok("    GAD3| (GAD3.2)    1.078    0.040   26.805    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.577    0.053   29.796    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.047    0.035   -1.346    0.178");],
[#NormalTok("    GAD4| (GAD4.2)    0.908    0.037   24.425    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.475    0.050   29.556    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.369    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.549    0.037   14.970    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.383    0.046   29.814    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.778    0.061   29.201    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.251                           ");],
[#NormalTok("   .GAD2              0.213                           ");],
[#NormalTok("   .GAD3              0.323                           ");],
[#NormalTok("   .GAD4              0.266                           ");],
[#NormalTok("   .GAD5              0.570                           ");],
[#NormalTok("   .GAD6              0.570                           ");],
[#NormalTok("   .GAD7              0.288                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.075    0.049   21.968    0.000");],
[#NormalTok("    GAD2              1.096    0.058   18.835    0.000");],
[#NormalTok("    GAD3              0.977    0.045   21.745    0.000");],
[#NormalTok("    GAD4              1.025    0.044   23.391    0.000");],
[#NormalTok("    GAD5              0.869    0.052   16.678    0.000");],
[#NormalTok("    GAD6              0.907    0.038   24.078    0.000");],
[#NormalTok("    GAD7              1.110    0.064   17.216    0.000");],));
]
]
We review the threshold model's output and confirm it matches our cross-group specifications. Loadings, residual variances, and the correlation between GAD2 and GAD3 should all be freely estimated across groups. Thresholds for the two groups should be same. We can also see that the degrees of freedom of the model has increased because of the additional constraints.

\(You might notice that the increase in degrees of freedom does not match the number of threshold constraints, which is 21. This situation is due to the fact that when thresholds are constrained, it is possible to free certain other parameters that were constrained in the baseline model. Specifically, while intercepts and scales were fixed at 0 and 1 respectively across the two groups in the baseline model, both are freely estimated #emph[in Group 2 (females)] in the Threshold model. These variations are part of the Wu and Estabrook @wu_2016 method of identifying invariance models such that all loadings and thresholds can be estimated and compared.)

Below, we add the threshold model's fit information to row 2 of the comparison table.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("scipen =");#NormalTok(" ");#DecValTok("999");#NormalTok(")");],
[#NormalTok("all.results[");#DecValTok("2");#NormalTok(",]");#OtherTok("<-");#FunctionTok("round");#NormalTok("(");#FunctionTok("data.matrix");#NormalTok("(");#FunctionTok("fitmeasures");#NormalTok("(fit.thresholds,");],
[#NormalTok("                      ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok("))),");],
[#NormalTok("                       ");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],));
]
We view the results in the fit comparison table.

#block[
#Skylighting(([#NormalTok("all.results");],));
#block[
#Skylighting(([#NormalTok("          chisq.scaled df pvalue rmsea.scaled rmsea.ci.lower.scaled");],
[#NormalTok("baseline       287.572 26     NA        0.078                 0.070");],
[#NormalTok("threshold      302.050 33     NA        0.071                 0.063");],
[#NormalTok("scalar              NA NA     NA           NA                    NA");],
[#NormalTok("partial1            NA NA     NA           NA                    NA");],
[#NormalTok("partial2            NA NA     NA           NA                    NA");],
[#NormalTok("          rmsea.ci.upper.scaled cfi.scaled tli.scaled");],
[#NormalTok("baseline                  0.087      0.993      0.988");],
[#NormalTok("threshold                 0.078      0.993      0.990");],
[#NormalTok("scalar                       NA         NA         NA");],
[#NormalTok("partial1                     NA         NA         NA");],
[#NormalTok("partial2                     NA         NA         NA");],));
]
]
We can now see the fit indices for the baseline and threshold models, but to compare them statistically we need to conduct a likelihood ratio test. Because we would like to demonstrate invariance in the loadings across gender, we hope for a non-significant result.

#block[
#Skylighting(([#FunctionTok("lavTestLRT");#NormalTok("(fit.baseline, fit.thresholds)");],));
#block[
#Skylighting(([],
[#NormalTok("Scaled Chi-Squared Difference Test (method = \"satorra.2000\")");],
[],
[#NormalTok("lavaan->lavTestLRT():  ");],
[#NormalTok("   lavaan NOTE: The \"Chisq\" column contains standard test statistics, not the ");],
[#NormalTok("   robust test that should be reported per model. A robust difference test is ");],
[#NormalTok("   a function of two standard (not robust) statistics.");],
[],
[#NormalTok("               Df AIC BIC  Chisq Chisq diff RMSEA Df diff Pr(>Chisq)");],
[#NormalTok("fit.baseline   26         125.09                                    ");],
[#NormalTok("fit.thresholds 33         128.30     8.7672     0       7     0.2698");],));
]
]
LRT test output includes the degrees of freedom for each model on the left (26 for the baseline model and 33 for the threshold model). It then presents the #emph[standard] chi-square values for the two models (as seen in the fit information at the top of the model output above). Above the output, R notes that those standard values were the appropriate values to use for the difference test, not the robust/scaled values appropriate for simply evaluating fit. R assures us the resulting chi-square difference value #emph[is] the appropriate difference test statistic. The good news is that the chi-square difference value is not significant, #strong[\(Pr(\>Chisq) = 0.2698)], so we have evidence of threshold invariance. We can argue that true latent levels of Anxiety in both males and females map similarly onto response options for the seven GAD items. This finding is an important element of our argument for the validity of GAD scores. We can proceed to testing scalar invariance.

== Step 5: Test Scalar Invariance; If Full Invariance is Not  Obtained, Test Partial Invariance
<step-5-test-scalar-invariance-if-full-invariance-is-not-obtained-test-partial-invariance>
In this step, we will determine if adding equality constraints on item loadings causes a significant decline in fit. We call the new model #strong[scalar] and change the #strong[group.equal] line to indicate loadings are now also constrained to be equal across groups.

#block[
#Skylighting(([#NormalTok("scalar ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("measEq.syntax");#NormalTok("(");#AttributeTok("configural.model =");#NormalTok(" GADscale,");],
[#NormalTok("                         ");#AttributeTok("data =");#NormalTok(" GADdata,");],
[#NormalTok("                         ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                         ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(",");],
[#NormalTok("                         ");#AttributeTok("ID.fac =");#NormalTok(" ");#StringTok("\"std.lv\"");#NormalTok(",");],
[#NormalTok("                         ");#AttributeTok("ID.cat =");#NormalTok(" ");#StringTok("\"Wu.Estabrook.2016\"");#NormalTok(",");],
[#NormalTok("                         ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(",");],
[#NormalTok("                         ");#AttributeTok("group.equal =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"thresholds\"");#NormalTok(", ");#StringTok("\"loadings\"");#NormalTok(")) ");],));
]
#block[
#Skylighting(([#NormalTok("model.scalar ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.character");#NormalTok("(scalar)");],));
]
#block[
#Skylighting(([#NormalTok("fit.scalar ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(model.scalar, ");],
[#NormalTok("                  ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                  ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");],));
]
We review the output to confirm the two-group modeling specifications are as expected. All thresholds and loadings should be the same for the two groups.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(fit.scalar)");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 42 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        73");],
[#NormalTok("  Number of equality constraints                    28");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               157.098     303.043");],
[#NormalTok("  Degrees of freedom                                39          39");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.527");],
[#NormalTok("  Shift parameter                                            4.809");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       145.467     145.467");],
[#NormalTok("    female                                     157.577     157.577");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.834    0.012   68.013    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.879    0.011   81.577    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.846    0.012   71.811    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.866    0.011   77.345    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.708    0.020   35.036    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.710    0.017   41.356    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.831    0.014   59.124    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.102    0.013    7.666    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.110    0.034    3.229    0.001");],
[#NormalTok("    GAD1| (GAD1.2)    1.159    0.040   28.680    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.601    0.049   32.573    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.359    0.034   10.479    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.248    0.042   29.763    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.752    0.053   32.768    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.104    0.034    3.085    0.002");],
[#NormalTok("    GAD3| (GAD3.2)    1.076    0.039   27.557    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.571    0.049   31.806    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.062    0.034   -1.817    0.069");],
[#NormalTok("    GAD4| (GAD4.2)    0.915    0.037   24.967    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.499    0.047   31.667    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.620    0.037   16.798    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.370    0.044   31.465    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.856    0.055   33.488    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.064    0.035   -1.862    0.063");],
[#NormalTok("    GAD6| (GAD6.2)    1.090    0.039   27.601    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.688    0.053   31.609    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.510    0.036   14.075    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.414    0.044   32.089    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.847    0.054   34.027    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.305                           ");],
[#NormalTok("   .GAD2              0.227                           ");],
[#NormalTok("   .GAD3              0.284                           ");],
[#NormalTok("   .GAD4              0.249                           ");],
[#NormalTok("   .GAD5              0.499                           ");],
[#NormalTok("   .GAD6              0.496                           ");],
[#NormalTok("   .GAD7              0.310                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.834    0.012   68.013    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.879    0.011   81.577    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.846    0.012   71.811    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.866    0.011   77.345    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.708    0.020   35.036    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.710    0.017   41.356    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.831    0.014   59.124    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.115    0.015    7.758    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.366    0.041    8.866    0.000");],
[#NormalTok("   .GAD2    (n.2.)    0.193    0.044    4.391    0.000");],
[#NormalTok("   .GAD3    (n.3.)    0.206    0.042    4.904    0.000");],
[#NormalTok("   .GAD4    (n.4.)    0.251    0.041    6.162    0.000");],
[#NormalTok("   .GAD5    (n.5.)    0.251    0.052    4.860    0.000");],
[#NormalTok("   .GAD6    (n.6.)    0.072    0.042    1.692    0.091");],
[#NormalTok("   .GAD7    (n.7.)    0.222    0.048    4.581    0.000");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.110    0.034    3.229    0.001");],
[#NormalTok("    GAD1| (GAD1.2)    1.159    0.040   28.680    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.601    0.049   32.573    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.359    0.034   10.479    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.248    0.042   29.763    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.752    0.053   32.768    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.104    0.034    3.085    0.002");],
[#NormalTok("    GAD3| (GAD3.2)    1.076    0.039   27.557    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.571    0.049   31.806    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.062    0.034   -1.817    0.069");],
[#NormalTok("    GAD4| (GAD4.2)    0.915    0.037   24.967    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.499    0.047   31.667    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.620    0.037   16.798    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.370    0.044   31.465    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.856    0.055   33.488    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.064    0.035   -1.862    0.063");],
[#NormalTok("    GAD6| (GAD6.2)    1.090    0.039   27.601    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.688    0.053   31.609    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.510    0.036   14.075    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.414    0.044   32.089    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.847    0.054   34.027    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    0.993    0.080   12.412    0.000");],
[#NormalTok("   .GAD1              0.279                           ");],
[#NormalTok("   .GAD2              0.257                           ");],
[#NormalTok("   .GAD3              0.316                           ");],
[#NormalTok("   .GAD4              0.285                           ");],
[#NormalTok("   .GAD5              0.389                           ");],
[#NormalTok("   .GAD6              0.460                           ");],
[#NormalTok("   .GAD7              0.367                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.016    0.036   28.459    0.000");],
[#NormalTok("    GAD2              0.988    0.035   28.205    0.000");],
[#NormalTok("    GAD3              0.987    0.034   28.662    0.000");],
[#NormalTok("    GAD4              0.985    0.035   28.494    0.000");],
[#NormalTok("    GAD5              1.062    0.041   26.014    0.000");],
[#NormalTok("    GAD6              1.021    0.035   28.957    0.000");],
[#NormalTok("    GAD7              0.975    0.035   28.085    0.000");],));
]
]
We add the scalar model's fit indices to the comparison table and then display the table.

#block[
#Skylighting(([#NormalTok("all.results[");#DecValTok("3");#NormalTok(",]");#OtherTok("<-");#FunctionTok("round");#NormalTok("(");#FunctionTok("data.matrix");#NormalTok("(");#FunctionTok("fitmeasures");#NormalTok("(fit.scalar,");],
[#NormalTok("                       ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok("))),");],
[#NormalTok("                       ");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],));
]
We examine the comparison fit information. It does not appear that chi-square has changed very much, the RMSEA appears better, and the CFI and TLI have not changed much.

#block[
#Skylighting(([#NormalTok("all.results");],));
#block[
#Skylighting(([#NormalTok("          chisq.scaled df pvalue rmsea.scaled rmsea.ci.lower.scaled");],
[#NormalTok("baseline       287.572 26     NA        0.078                 0.070");],
[#NormalTok("threshold      302.050 33     NA        0.071                 0.063");],
[#NormalTok("scalar         303.043 39     NA        0.064                 0.058");],
[#NormalTok("partial1            NA NA     NA           NA                    NA");],
[#NormalTok("partial2            NA NA     NA           NA                    NA");],
[#NormalTok("          rmsea.ci.upper.scaled cfi.scaled tli.scaled");],
[#NormalTok("baseline                  0.087      0.993      0.988");],
[#NormalTok("threshold                 0.078      0.993      0.990");],
[#NormalTok("scalar                    0.071      0.993      0.992");],
[#NormalTok("partial1                     NA         NA         NA");],
[#NormalTok("partial2                     NA         NA         NA");],));
]
]
We run the likelihood ratio test to determine if the change in fit is statistically significant. The comparison is between the thresholds-only model and the scalar model with thresholds and loadings constrained.

#block[
#Skylighting(([#FunctionTok("lavTestLRT");#NormalTok("(fit.thresholds, fit.scalar)");],));
#block[
#Skylighting(([],
[#NormalTok("Scaled Chi-Squared Difference Test (method = \"satorra.2000\")");],
[],
[#NormalTok("lavaan->lavTestLRT():  ");],
[#NormalTok("   lavaan NOTE: The \"Chisq\" column contains standard test statistics, not the ");],
[#NormalTok("   robust test that should be reported per model. A robust difference test is ");],
[#NormalTok("   a function of two standard (not robust) statistics.");],
[],
[#NormalTok("               Df AIC BIC Chisq Chisq diff    RMSEA Df diff  Pr(>Chisq)    ");],
[#NormalTok("fit.thresholds 33         128.3                                            ");],
[#NormalTok("fit.scalar     39         157.1     33.321 0.048146       6 0.000009095 ***");],
[#NormalTok("---");],
[#NormalTok("Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1");],));
]
]
The LRT results indicate that adding loading constraints significantly increased chi-square. The p value (#strong[Pr(\>Chisq)]) of the statistic is much smaller than .05. We cannot tell from these results how many loadings or which loadings were non-invariant. We will have to systematically explore partial invariance to determine the magnitude and nature of the non-invariance.

=== Partial Invariance Testing of the GAD Loadings
<partial-invariance-testing-of-the-gad-loadings>
We will proceed through three steps. The first is to get modification indices using a test appropriate for measurement invariance testing according to Lavaan. (Note that the modification index method demonstrated in Svetina et al.~ @svetina_2020 is not the one recommended by #emph[lavaan]). The second step is to obtain a table that helps us interpret the modification indices. The third step will be to run a new model that relaxes the constraint for the loading with the largest modification index.

==== Partial Invariance Step 1
<partial-invariance-step-1>
Get a list of parameters that are contributing to the decline in fit. We name the most recent model (fit.scalar) and use the #strong[lavTestScore] function to get modification indices.

#block[
#Skylighting(([#FunctionTok("lavTestScore");#NormalTok("(fit.scalar)");],));
#block[
#Skylighting(([#NormalTok("Warning: lavaan->lavTestScore():  ");],
[#NormalTok("   se is not `standard'; not implemented yet; falling back to ordinary score ");],
[#NormalTok("   test");],));
]
#block[
#Skylighting(([#NormalTok("$test");],
[],
[#NormalTok("total score test:");],
[],
[#NormalTok("   test     X2 df p.value");],
[#NormalTok("1 score 31.919 28   0.278");],
[],
[#NormalTok("$uni");],
[],
[#NormalTok("univariate score tests:");],
[],
[#NormalTok("     lhs op   rhs     X2 df p.value");],
[#NormalTok("1   .p1. == .p53.  1.810  1   0.178");],
[#NormalTok("2   .p2. == .p54.  3.980  1   0.046");],
[#NormalTok("3   .p3. == .p55.  0.056  1   0.814");],
[#NormalTok("4   .p4. == .p56.  0.950  1   0.330");],
[#NormalTok("5   .p5. == .p57. 10.563  1   0.001");],
[#NormalTok("6   .p6. == .p58. 10.771  1   0.001");],
[#NormalTok("7   .p7. == .p59.  5.183  1   0.023");],
[#NormalTok("8   .p8. == .p60.  1.258  1   0.262");],
[#NormalTok("9   .p9. == .p61.  0.001  1   0.978");],
[#NormalTok("10 .p10. == .p62.  1.705  1   0.192");],
[#NormalTok("11 .p11. == .p63.  3.825  1   0.050");],
[#NormalTok("12 .p12. == .p64.  0.976  1   0.323");],
[#NormalTok("13 .p13. == .p65.  1.406  1   0.236");],
[#NormalTok("14 .p14. == .p66.  0.047  1   0.829");],
[#NormalTok("15 .p15. == .p67.  0.005  1   0.946");],
[#NormalTok("16 .p16. == .p68.  0.029  1   0.866");],
[#NormalTok("17 .p17. == .p69.  1.458  1   0.227");],
[#NormalTok("18 .p18. == .p70.  1.130  1   0.288");],
[#NormalTok("19 .p19. == .p71.  0.004  1   0.947");],
[#NormalTok("20 .p20. == .p72. 12.007  1   0.001");],
[#NormalTok("21 .p21. == .p73.  5.950  1   0.015");],
[#NormalTok("22 .p22. == .p74.  1.994  1   0.158");],
[#NormalTok("23 .p23. == .p75. 10.744  1   0.001");],
[#NormalTok("24 .p24. == .p76.  3.411  1   0.065");],
[#NormalTok("25 .p25. == .p77.  2.399  1   0.121");],
[#NormalTok("26 .p26. == .p78.  5.594  1   0.018");],
[#NormalTok("27 .p27. == .p79.  2.456  1   0.117");],
[#NormalTok("28 .p28. == .p80.  1.051  1   0.305");],));
]
]
#emph[lavaan] gives us a table that shows the expected change in chi-square for relaxing one loading constraint at a time. #strong[lhs] stands for the variable on the left side of a relationship; #strong[op] stands for the operator (e.g., #strong["=\~"] for loadings); and #strong[rhs] stands for the variable on the right side of a relationship. The last two columns give the change in df (which will always be 1 because we will be adding just one parameter), and the p value of the proposed change. The 4th column (X#super[2]) is the expected #emph[change] in chi-square if we relax the parameter. Any change in chi-score greater that 3.84 is significant at p \< .05. Any change less than 3.84 will not be helpful.

If we scroll through the three screens of the table, we can see that there are four modification indices over 10.0. Freeing one of those parameters would reduce the chi-square difference between the threshold and scalar models by about 10 points. Note that parameters p5 and p57 represent the same loading; one is for the male group and the other is for females. This is all great information but we don't know, for example, which parameters ".p5." and ".p57." are!

==== Partial Invariance Step 2
<partial-invariance-step-2>
We obtain another table that links parameter labels in the #strong[lavTestScore] output to our variable names. First we will make an object (we'll call it #strong[param] for parameters) that lists all the parameters in the model by their numbers and variable names.

#block[
#Skylighting(([#NormalTok("param ");#OtherTok("<-");#FunctionTok("parTable");#NormalTok("(fit.scalar)");],));
]
We could look at the full list of parameters in the model; instead we'll extract just loadings by referring to the operator "=\~". There are 14 entries in the resulting table, seven loadings for males and seven for females.

#block[
#Skylighting(([#FunctionTok("subset");#NormalTok("(param, op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(",)");],));
#block[
#Skylighting(([#NormalTok("   id lhs op  rhs user block group free ustart exo      label plabel start");],
[#NormalTok("1   1 ANX =~ GAD1    1     1     1    1     NA   0 lambda.1_1   .p1. 0.835");],
[#NormalTok("2   2 ANX =~ GAD2    1     1     1    2     NA   0 lambda.2_1   .p2. 0.922");],
[#NormalTok("3   3 ANX =~ GAD3    1     1     1    3     NA   0 lambda.3_1   .p3. 0.889");],
[#NormalTok("4   4 ANX =~ GAD4    1     1     1    4     NA   0 lambda.4_1   .p4. 0.843");],
[#NormalTok("5   5 ANX =~ GAD5    1     1     1    5     NA   0 lambda.5_1   .p5. 0.668");],
[#NormalTok("6   6 ANX =~ GAD6    1     1     1    6     NA   0 lambda.6_1   .p6. 0.672");],
[#NormalTok("7   7 ANX =~ GAD7    1     1     1    7     NA   0 lambda.7_1   .p7. 0.826");],
[#NormalTok("53 53 ANX =~ GAD1    1     2     2   30     NA   0 lambda.1_1  .p53. 1.000");],
[#NormalTok("54 54 ANX =~ GAD2    1     2     2   31     NA   0 lambda.2_1  .p54. 1.059");],
[#NormalTok("55 55 ANX =~ GAD3    1     2     2   32     NA   0 lambda.3_1  .p55. 1.038");],
[#NormalTok("56 56 ANX =~ GAD4    1     2     2   33     NA   0 lambda.4_1  .p56. 0.985");],
[#NormalTok("57 57 ANX =~ GAD5    1     2     2   34     NA   0 lambda.5_1  .p57. 0.862");],
[#NormalTok("58 58 ANX =~ GAD6    1     2     2   35     NA   0 lambda.6_1  .p58. 0.863");],
[#NormalTok("59 59 ANX =~ GAD7    1     2     2   36     NA   0 lambda.7_1  .p59. 0.938");],
[#NormalTok("     est    se");],
[#NormalTok("1  0.834 0.012");],
[#NormalTok("2  0.879 0.011");],
[#NormalTok("3  0.846 0.012");],
[#NormalTok("4  0.866 0.011");],
[#NormalTok("5  0.708 0.020");],
[#NormalTok("6  0.710 0.017");],
[#NormalTok("7  0.831 0.014");],
[#NormalTok("53 0.834 0.012");],
[#NormalTok("54 0.879 0.011");],
[#NormalTok("55 0.846 0.012");],
[#NormalTok("56 0.866 0.011");],
[#NormalTok("57 0.708 0.020");],
[#NormalTok("58 0.710 0.017");],
[#NormalTok("59 0.831 0.014");],));
]
]
From the first table above, we are most interested in parameters p5, p6, p20, and 23. From the first few columns of the second table, we can see that parameters p5 and p6 are loadings. P20 and p23 are not in the loadings subset table, so they are not relevant to our threshold vs.~scalar model comparison.

NOTE: If we wanted parameter information only thresholds, we could ask for that subset of the parameter table using this syntax: #strong[param\[param\$op == "|", \]]

#emph[Partial Invariance Step 3]. we can see that parameters 5 (p5)and 57 (p57) are the loadings for GAD5 for males and females, respectively. Parameters 6 and 58 are the loadings for GAD6 for the respective groups. To be systematic, we will start with GAD6 because it has the largest modification index (even though the two are virtually the same). We will retest the scalar model with no equality constraint on GAD6 (this could also be phrased as "we will #emph[release] or #emph[relax] the equality constraint between the groups.")

=== Partial Invariance Model 1
<partial-invariance-model-1>
The syntax for testing partial invariance of the GAD5 loading is below. We have renamed the model to partial1 and added a #emph[group.partial] argument on the last line to indicate that we want to relax the loading constraint for GAD5.

#block[
#Skylighting(([#NormalTok("partial1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("measEq.syntax");#NormalTok("(");#AttributeTok("configural.model =");#NormalTok(" GADscale,");],
[#NormalTok("                          ");#AttributeTok("data =");#NormalTok(" GADdata,");],
[#NormalTok("                          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.fac =");#NormalTok(" ");#StringTok("\"std.lv\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.cat =");#NormalTok(" ");#StringTok("\"Wu.Estabrook.2016\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group.equal =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"loadings\"");#NormalTok(", ");#StringTok("\"thresholds\"");#NormalTok("),");],
[#NormalTok("                          ");#AttributeTok("group.partial =");#NormalTok(" ");#StringTok("\"ANX =~ GAD6\"");#NormalTok(")");],));
]
#block[
#Skylighting(([#NormalTok("model.partial1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.character");#NormalTok("(partial1)");],));
]
#block[
#Skylighting(([#NormalTok("fit.partial1 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(model.partial1, ");],
[#NormalTok("                    ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                    ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(", ");],
[#NormalTok("                    ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                    ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(") ");],));
]
We review the model output carefully to be sure the partial invariant specifications are correct. All loadings and thresholds should be the same across groups except for the loading for GAD6.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(fit.partial1)");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 51 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        73");],
[#NormalTok("  Number of equality constraints                    27");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               146.317     299.467");],
[#NormalTok("  Degrees of freedom                                38          38");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.495");],
[#NormalTok("  Shift parameter                                            4.021");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       141.414     141.414");],
[#NormalTok("    female                                     158.054     158.054");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.835    0.012   67.923    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.881    0.011   81.528    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.848    0.012   71.765    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.868    0.011   77.104    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.710    0.020   35.081    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.697    0.019   36.656    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.832    0.014   59.020    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.099    0.013    7.428    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.122    0.034    3.564    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.151    0.040   28.492    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.584    0.049   32.210    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.369    0.034   10.736    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.241    0.042   29.619    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.736    0.054   32.420    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.115    0.034    3.390    0.001");],
[#NormalTok("    GAD3| (GAD3.2)    1.069    0.039   27.399    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.555    0.050   31.415    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.050    0.034   -1.475    0.140");],
[#NormalTok("    GAD4| (GAD4.2)    0.910    0.037   24.823    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.481    0.048   31.077    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.629    0.037   16.914    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.362    0.043   31.444    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.838    0.055   33.283    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.369    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.519    0.036   14.302    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.407    0.044   31.948    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.831    0.054   33.673    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.303                           ");],
[#NormalTok("   .GAD2              0.224                           ");],
[#NormalTok("   .GAD3              0.281                           ");],
[#NormalTok("   .GAD4              0.247                           ");],
[#NormalTok("   .GAD5              0.497                           ");],
[#NormalTok("   .GAD6              0.515                           ");],
[#NormalTok("   .GAD7              0.308                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.835    0.012   67.923    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.881    0.011   81.528    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.848    0.012   71.765    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.868    0.011   77.104    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.710    0.020   35.081    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.834    0.042   19.706    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.832    0.014   59.020    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.111    0.014    7.800    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.378    0.041    9.248    0.000");],
[#NormalTok("   .GAD2    (n.2.)    0.213    0.044    4.895    0.000");],
[#NormalTok("   .GAD3    (n.3.)    0.220    0.042    5.297    0.000");],
[#NormalTok("   .GAD4    (n.4.)    0.262    0.040    6.499    0.000");],
[#NormalTok("   .GAD5    (n.5.)    0.274    0.052    5.270    0.000");],
[#NormalTok("   .GAD6    (n.6.)    0.005    0.045    0.115    0.909");],
[#NormalTok("   .GAD7    (n.7.)    0.246    0.048    5.113    0.000");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.122    0.034    3.564    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.151    0.040   28.492    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.584    0.049   32.210    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.369    0.034   10.736    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.241    0.042   29.619    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.736    0.054   32.420    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.115    0.034    3.390    0.001");],
[#NormalTok("    GAD3| (GAD3.2)    1.069    0.039   27.399    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.555    0.050   31.415    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.050    0.034   -1.475    0.140");],
[#NormalTok("    GAD4| (GAD4.2)    0.910    0.037   24.823    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.481    0.048   31.077    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.629    0.037   16.914    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.362    0.043   31.444    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.838    0.055   33.283    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.369    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.519    0.036   14.302    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.407    0.044   31.948    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.831    0.054   33.673    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    0.930    0.078   11.913    0.000");],
[#NormalTok("   .GAD1              0.264                           ");],
[#NormalTok("   .GAD2              0.244                           ");],
[#NormalTok("   .GAD3              0.301                           ");],
[#NormalTok("   .GAD4              0.270                           ");],
[#NormalTok("   .GAD5              0.368                           ");],
[#NormalTok("   .GAD6              0.570                           ");],
[#NormalTok("   .GAD7              0.346                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.047    0.038   27.563    0.000");],
[#NormalTok("    GAD2              1.018    0.037   27.208    0.000");],
[#NormalTok("    GAD3              1.016    0.037   27.657    0.000");],
[#NormalTok("    GAD4              1.015    0.037   27.524    0.000");],
[#NormalTok("    GAD5              1.094    0.044   24.836    0.000");],
[#NormalTok("    GAD6              0.907    0.038   24.078    0.000");],
[#NormalTok("    GAD7              1.005    0.037   27.279    0.000");],));
]
]
#block[
#Skylighting(([#NormalTok("all.results[");#DecValTok("4");#NormalTok(",]");#OtherTok("<-");#FunctionTok("round");#NormalTok("(");#FunctionTok("data.matrix");#NormalTok("(");#FunctionTok("fitmeasures");#NormalTok("(fit.partial1,");],
[#NormalTok("                       ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok("))),");],
[#NormalTok("                       ");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],));
]
#block[
#Skylighting(([#NormalTok("all.results");],));
#block[
#Skylighting(([#NormalTok("          chisq.scaled df pvalue rmsea.scaled rmsea.ci.lower.scaled");],
[#NormalTok("baseline       287.572 26     NA        0.078                 0.070");],
[#NormalTok("threshold      302.050 33     NA        0.071                 0.063");],
[#NormalTok("scalar         303.043 39     NA        0.064                 0.058");],
[#NormalTok("partial1       299.467 38     NA        0.065                 0.058");],
[#NormalTok("partial2            NA NA     NA           NA                    NA");],
[#NormalTok("          rmsea.ci.upper.scaled cfi.scaled tli.scaled");],
[#NormalTok("baseline                  0.087      0.993      0.988");],
[#NormalTok("threshold                 0.078      0.993      0.990");],
[#NormalTok("scalar                    0.071      0.993      0.992");],
[#NormalTok("partial1                  0.072      0.993      0.992");],
[#NormalTok("partial2                     NA         NA         NA");],));
]
]
The table indicates that fit changed very little with the relaxation of the constraint. Note at this point, when we are relaxing constraints, we expect that the fit of the scalar model will go up. We are hoping fit improves enough so the comparison of the new scalar model to the threshold model becomes non-significant. If it does, we have identified the source of non-invariance and can retain this partially-invariance model.

#block[
#Skylighting(([#FunctionTok("lavTestLRT");#NormalTok("(fit.thresholds, fit.partial1)");],));
#block[
#Skylighting(([],
[#NormalTok("Scaled Chi-Squared Difference Test (method = \"satorra.2000\")");],
[],
[#NormalTok("lavaan->lavTestLRT():  ");],
[#NormalTok("   lavaan NOTE: The \"Chisq\" column contains standard test statistics, not the ");],
[#NormalTok("   robust test that should be reported per model. A robust difference test is ");],
[#NormalTok("   a function of two standard (not robust) statistics.");],
[],
[#NormalTok("               Df AIC BIC  Chisq Chisq diff    RMSEA Df diff Pr(>Chisq)    ");],
[#NormalTok("fit.thresholds 33         128.30                                           ");],
[#NormalTok("fit.partial1   38         146.32     22.996 0.039851       5  0.0003381 ***");],
[#NormalTok("---");],
[#NormalTok("Signif. codes:  0 '***' 0.001 '**' 0.01 '*' 0.05 '.' 0.1 ' ' 1");],));
]
]
Unfortunately, freeing the factor loading for GAD6 did not solve the non-invariance problem between the partial scalar and threshold models. Therefore, we repeat the steps taken earlier to identify a possible source of the non-invariance. Modification indices will be at least slightly different for every new model, so we need a new version of the indices. We quickly see that the loading for GAD5 remains the next best option; its modification index is 14.012 points.

#block[
#Skylighting(([#FunctionTok("lavTestScore");#NormalTok("(fit.partial1)");],));
#block[
#Skylighting(([#NormalTok("Warning: lavaan->lavTestScore():  ");],
[#NormalTok("   se is not `standard'; not implemented yet; falling back to ordinary score ");],
[#NormalTok("   test");],));
]
#block[
#Skylighting(([#NormalTok("$test");],
[],
[#NormalTok("total score test:");],
[],
[#NormalTok("   test     X2 df p.value");],
[#NormalTok("1 score 21.212 27   0.776");],
[],
[#NormalTok("$uni");],
[],
[#NormalTok("univariate score tests:");],
[],
[#NormalTok("     lhs op   rhs     X2 df p.value");],
[#NormalTok("1   .p1. == .p53.  0.411  1   0.522");],
[#NormalTok("2   .p2. == .p54.  2.079  1   0.149");],
[#NormalTok("3   .p3. == .p55.  0.816  1   0.366");],
[#NormalTok("4   .p4. == .p56.  0.062  1   0.803");],
[#NormalTok("5   .p5. == .p57. 14.012  1   0.000");],
[#NormalTok("6   .p7. == .p59.  3.080  1   0.079");],
[#NormalTok("7   .p8. == .p60.  0.195  1   0.659");],
[#NormalTok("8   .p9. == .p61.  0.091  1   0.762");],
[#NormalTok("9  .p10. == .p62.  0.735  1   0.391");],
[#NormalTok("10 .p11. == .p63.  2.055  1   0.152");],
[#NormalTok("11 .p12. == .p64.  0.587  1   0.444");],
[#NormalTok("12 .p13. == .p65.  0.642  1   0.423");],
[#NormalTok("13 .p14. == .p66.  0.713  1   0.399");],
[#NormalTok("14 .p15. == .p67.  0.094  1   0.759");],
[#NormalTok("15 .p16. == .p68.  0.360  1   0.549");],
[#NormalTok("16 .p17. == .p69.  0.294  1   0.588");],
[#NormalTok("17 .p18. == .p70.  0.701  1   0.402");],
[#NormalTok("18 .p19. == .p71.  0.187  1   0.666");],
[#NormalTok("19 .p20. == .p72. 15.414  1   0.000");],
[#NormalTok("20 .p21. == .p73.  6.950  1   0.008");],
[#NormalTok("21 .p22. == .p74.  3.042  1   0.081");],
[#NormalTok("22 .p23. == .p75.  0.316  1   0.574");],
[#NormalTok("23 .p24. == .p76.  0.316  1   0.574");],
[#NormalTok("24 .p25. == .p77.  0.316  1   0.574");],
[#NormalTok("25 .p26. == .p78.  3.479  1   0.062");],
[#NormalTok("26 .p27. == .p79.  1.779  1   0.182");],
[#NormalTok("27 .p28. == .p80.  0.446  1   0.504");],));
]
]
#block[
#Skylighting(([#NormalTok("param2 ");#OtherTok("<-");#FunctionTok("parTable");#NormalTok("(fit.partial1)");],));
]
Extract loading parameters from the parameter table.

#block[
#Skylighting(([#FunctionTok("subset");#NormalTok("(param2, op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(",)");],));
#block[
#Skylighting(([#NormalTok("   id lhs op  rhs user block group free ustart exo         label plabel start");],
[#NormalTok("1   1 ANX =~ GAD1    1     1     1    1     NA   0    lambda.1_1   .p1. 0.835");],
[#NormalTok("2   2 ANX =~ GAD2    1     1     1    2     NA   0    lambda.2_1   .p2. 0.922");],
[#NormalTok("3   3 ANX =~ GAD3    1     1     1    3     NA   0    lambda.3_1   .p3. 0.889");],
[#NormalTok("4   4 ANX =~ GAD4    1     1     1    4     NA   0    lambda.4_1   .p4. 0.843");],
[#NormalTok("5   5 ANX =~ GAD5    1     1     1    5     NA   0    lambda.5_1   .p5. 0.668");],
[#NormalTok("6   6 ANX =~ GAD6    1     1     1    6     NA   0 lambda.6_1.g1   .p6. 0.672");],
[#NormalTok("7   7 ANX =~ GAD7    1     1     1    7     NA   0    lambda.7_1   .p7. 0.826");],
[#NormalTok("53 53 ANX =~ GAD1    1     2     2   30     NA   0    lambda.1_1  .p53. 1.000");],
[#NormalTok("54 54 ANX =~ GAD2    1     2     2   31     NA   0    lambda.2_1  .p54. 1.059");],
[#NormalTok("55 55 ANX =~ GAD3    1     2     2   32     NA   0    lambda.3_1  .p55. 1.038");],
[#NormalTok("56 56 ANX =~ GAD4    1     2     2   33     NA   0    lambda.4_1  .p56. 0.985");],
[#NormalTok("57 57 ANX =~ GAD5    1     2     2   34     NA   0    lambda.5_1  .p57. 0.862");],
[#NormalTok("58 58 ANX =~ GAD6    1     2     2   35     NA   0 lambda.6_1.g2  .p58. 0.863");],
[#NormalTok("59 59 ANX =~ GAD7    1     2     2   36     NA   0    lambda.7_1  .p59. 0.938");],
[#NormalTok("     est    se");],
[#NormalTok("1  0.835 0.012");],
[#NormalTok("2  0.881 0.011");],
[#NormalTok("3  0.848 0.012");],
[#NormalTok("4  0.868 0.011");],
[#NormalTok("5  0.710 0.020");],
[#NormalTok("6  0.697 0.019");],
[#NormalTok("7  0.832 0.014");],
[#NormalTok("53 0.835 0.012");],
[#NormalTok("54 0.881 0.011");],
[#NormalTok("55 0.848 0.012");],
[#NormalTok("56 0.868 0.011");],
[#NormalTok("57 0.710 0.020");],
[#NormalTok("58 0.834 0.042");],
[#NormalTok("59 0.832 0.014");],));
]
]
After confirming that the loading for GAD6 on Anxiety is still p5, we specify a second partial invariance model with the loadings for GAD5 and GAD6 freely estimated across the two groups. We have renamed the model "partial2" and changed the specification of the #strong[group.partial function].

=== Partial Invariance Model 2
<partial-invariance-model-2>
#block[
#Skylighting(([#NormalTok("partial2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("measEq.syntax");#NormalTok("(");#AttributeTok("configural.model =");#NormalTok(" GADscale,");],
[#NormalTok("                          ");#AttributeTok("data =");#NormalTok(" GADdata,");],
[#NormalTok("                          ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.fac =");#NormalTok(" ");#StringTok("\"std.lv\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("ID.cat =");#NormalTok(" ");#StringTok("\"Wu.Estabrook.2016\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(",");],
[#NormalTok("                          ");#AttributeTok("group.equal =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"loadings\"");#NormalTok(", ");#StringTok("\"thresholds\"");#NormalTok("),");],
[#NormalTok("                          ");#AttributeTok("group.partial =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"ANX =~ GAD6\"");#NormalTok(", ");#StringTok("\"ANX =~ GAD5\"");#NormalTok("))");],));
]
#block[
#Skylighting(([#NormalTok("model.partial2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.character");#NormalTok("(partial2)");],));
]
#block[
#Skylighting(([#NormalTok("fit.partial2 ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(model.partial2, ");],
[#NormalTok("                    ");#AttributeTok("data =");#NormalTok(" GADdata, ");],
[#NormalTok("                    ");#AttributeTok("group =");#NormalTok(" ");#StringTok("\"gender\"");#NormalTok(", ");],
[#NormalTok("                    ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("                    ");#AttributeTok("parameterization =");#NormalTok(" ");#StringTok("\"delta\"");#NormalTok(")");],));
]
#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(fit.partial2)");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 62 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        73");],
[#NormalTok("  Number of equality constraints                    26");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               132.302     285.929");],
[#NormalTok("  Degrees of freedom                                37          37");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.468");],
[#NormalTok("  Shift parameter                                            3.361");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       128.746     128.746");],
[#NormalTok("    female                                     157.183     157.183");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.012   67.869    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.882    0.011   81.542    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.850    0.012   71.785    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.011   76.928    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.697    0.022   31.933    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.697    0.019   36.636    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.833    0.014   59.016    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.096    0.013    7.227    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.000                           ");],
[#NormalTok("   .GAD2    (n.2.)    0.000                           ");],
[#NormalTok("   .GAD3    (n.3.)    0.000                           ");],
[#NormalTok("   .GAD4    (n.4.)    0.000                           ");],
[#NormalTok("   .GAD5    (n.5.)    0.000                           ");],
[#NormalTok("   .GAD6    (n.6.)    0.000                           ");],
[#NormalTok("   .GAD7    (n.7.)    0.000                           ");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.034    3.886    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.040   28.312    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.049   31.881    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.377    0.034   11.024    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.235    0.042   29.498    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.722    0.054   32.122    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.125    0.034    3.681    0.000");],
[#NormalTok("    GAD3| (GAD3.2)    1.063    0.039   27.266    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.540    0.049   31.140    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.040    0.034   -1.174    0.241");],
[#NormalTok("    GAD4| (GAD4.2)    0.905    0.037   24.690    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.466    0.048   30.639    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.368    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.527    0.036   14.561    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.400    0.044   31.796    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.816    0.054   33.419    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    1.000                           ");],
[#NormalTok("   .GAD1              0.301                           ");],
[#NormalTok("   .GAD2              0.221                           ");],
[#NormalTok("   .GAD3              0.278                           ");],
[#NormalTok("   .GAD4              0.244                           ");],
[#NormalTok("   .GAD5              0.514                           ");],
[#NormalTok("   .GAD6              0.515                           ");],
[#NormalTok("   .GAD7              0.306                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.000                           ");],
[#NormalTok("    GAD2              1.000                           ");],
[#NormalTok("    GAD3              1.000                           ");],
[#NormalTok("    GAD4              1.000                           ");],
[#NormalTok("    GAD5              1.000                           ");],
[#NormalTok("    GAD6              1.000                           ");],
[#NormalTok("    GAD7              1.000                           ");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("  ANX =~                                              ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.012   67.869    0.000");],
[#NormalTok("    GAD2    (l.2_)    0.882    0.011   81.542    0.000");],
[#NormalTok("    GAD3    (l.3_)    0.850    0.012   71.785    0.000");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.011   76.928    0.000");],
[#NormalTok("    GAD5    (l.5_)    0.927    0.062   14.943    0.000");],
[#NormalTok("    GAD6    (l.6_)    0.859    0.045   19.209    0.000");],
[#NormalTok("    GAD7    (l.7_)    0.833    0.014   59.016    0.000");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok(" .GAD2 ~~                                             ");],
[#NormalTok("   .GAD3    (t.3_)    0.107    0.014    7.839    0.000");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("   .GAD1    (n.1.)    0.388    0.040    9.618    0.000");],
[#NormalTok("   .GAD2    (n.2.)    0.231    0.043    5.391    0.000");],
[#NormalTok("   .GAD3    (n.3.)    0.233    0.041    5.675    0.000");],
[#NormalTok("   .GAD4    (n.4.)    0.271    0.040    6.809    0.000");],
[#NormalTok("   .GAD5    (n.5.)    0.076    0.065    1.161    0.246");],
[#NormalTok("   .GAD6    (n.6.)    0.005    0.045    0.115    0.909");],
[#NormalTok("   .GAD7    (n.7.)    0.267    0.047    5.633    0.000");],
[#NormalTok("    ANX     (a.1.)    0.000                           ");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.034    3.886    0.000");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.040   28.312    0.000");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.049   31.881    0.000");],
[#NormalTok("    GAD2| (GAD2.1)    0.377    0.034   11.024    0.000");],
[#NormalTok("    GAD2| (GAD2.2)    1.235    0.042   29.498    0.000");],
[#NormalTok("    GAD2| (GAD2.3)    1.722    0.054   32.122    0.000");],
[#NormalTok("    GAD3| (GAD3.1)    0.125    0.034    3.681    0.000");],
[#NormalTok("    GAD3| (GAD3.2)    1.063    0.039   27.266    0.000");],
[#NormalTok("    GAD3| (GAD3.3)    1.540    0.049   31.140    0.000");],
[#NormalTok("    GAD4| (GAD4.1)   -0.040    0.034   -1.174    0.241");],
[#NormalTok("    GAD4| (GAD4.2)    0.905    0.037   24.690    0.000");],
[#NormalTok("    GAD4| (GAD4.3)    1.466    0.048   30.639    0.000");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.368    0.000");],
[#NormalTok("    GAD7| (GAD7.1)    0.527    0.036   14.561    0.000");],
[#NormalTok("    GAD7| (GAD7.2)    1.400    0.044   31.796    0.000");],
[#NormalTok("    GAD7| (GAD7.3)    1.816    0.054   33.419    0.000");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    ANX     (p.1_)    0.877    0.075   11.706    0.000");],
[#NormalTok("   .GAD1              0.251                           ");],
[#NormalTok("   .GAD2              0.232                           ");],
[#NormalTok("   .GAD3              0.287                           ");],
[#NormalTok("   .GAD4              0.258                           ");],
[#NormalTok("   .GAD5              0.570                           ");],
[#NormalTok("   .GAD6              0.570                           ");],
[#NormalTok("   .GAD7              0.329                           ");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)");],
[#NormalTok("    GAD1              1.076    0.039   27.261    0.000");],
[#NormalTok("    GAD2              1.045    0.039   26.840    0.000");],
[#NormalTok("    GAD3              1.043    0.038   27.295    0.000");],
[#NormalTok("    GAD4              1.043    0.039   27.069    0.000");],
[#NormalTok("    GAD5              0.869    0.052   16.678    0.000");],
[#NormalTok("    GAD6              0.907    0.038   24.078    0.000");],
[#NormalTok("    GAD7              1.033    0.038   26.870    0.000");],));
]
]
We confirm that the factor loadings for GAD5 and GAD6 are different for males and females. All other loadings and all thresholds are the same across groups.

#block[
#Skylighting(([#NormalTok("all.results[");#DecValTok("5");#NormalTok(",]");#OtherTok("<-");#FunctionTok("round");#NormalTok("(");#FunctionTok("data.matrix");#NormalTok("(");#FunctionTok("fitmeasures");#NormalTok("(fit.partial2,");],
[#NormalTok("                       ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(",");#StringTok("\"df\"");#NormalTok(",");#StringTok("\"pvalue\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.scaled\"");#NormalTok(",");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");],
[#NormalTok("                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"tli.scaled\"");#NormalTok("))),");],
[#NormalTok("                       ");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],));
]
#block[
#Skylighting(([#NormalTok("all.results");],));
#block[
#Skylighting(([#NormalTok("          chisq.scaled df pvalue rmsea.scaled rmsea.ci.lower.scaled");],
[#NormalTok("baseline       287.572 26     NA        0.078                 0.070");],
[#NormalTok("threshold      302.050 33     NA        0.071                 0.063");],
[#NormalTok("scalar         303.043 39     NA        0.064                 0.058");],
[#NormalTok("partial1       299.467 38     NA        0.065                 0.058");],
[#NormalTok("partial2       285.929 37     NA        0.064                 0.057");],
[#NormalTok("          rmsea.ci.upper.scaled cfi.scaled tli.scaled");],
[#NormalTok("baseline                  0.087      0.993      0.988");],
[#NormalTok("threshold                 0.078      0.993      0.990");],
[#NormalTok("scalar                    0.071      0.993      0.992");],
[#NormalTok("partial1                  0.072      0.993      0.992");],
[#NormalTok("partial2                  0.071      0.993      0.992");],));
]
]
We now have filled all 5 rows of the fit comparison table. Chi-square stayed within about 18 points of itself across all the models. Chi-square for the final model was actually slightly lower than for the baseline model. The RMSEA of the final model and its upper confidence bound are better than they were in the baseline model, but still over our pre-specified criterion. CFI and TLI values are high. The big question: “How does the fit of this model compare to the threshold model?

#block[
#Skylighting(([#FunctionTok("lavTestLRT");#NormalTok("(fit.thresholds, fit.partial2)");],));
#block[
#Skylighting(([],
[#NormalTok("Scaled Chi-Squared Difference Test (method = \"satorra.2000\")");],
[],
[#NormalTok("lavaan->lavTestLRT():  ");],
[#NormalTok("   lavaan NOTE: The \"Chisq\" column contains standard test statistics, not the ");],
[#NormalTok("   robust test that should be reported per model. A robust difference test is ");],
[#NormalTok("   a function of two standard (not robust) statistics.");],
[],
[#NormalTok("               Df AIC BIC Chisq Chisq diff RMSEA Df diff Pr(>Chisq)");],
[#NormalTok("fit.thresholds 33         128.3                                    ");],
[#NormalTok("fit.partial2   37         132.3     5.8074     0       4      0.214");],));
]
]
The fit of the partial2 model With two non-invariant loadings freed is no longer significantly worse than the fit of the threshold model. We can stop with this model. To keep our focus on the unstandardized estimates relevant to invariance testing, we have not been asking for standardized estimates. We can run the summary model statement again with syntax asking for standardized estimates; we'll also so ask for full fit output because it includes information not in the comparison table.

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" fit.partial2,");],
[#NormalTok("        ");#AttributeTok("fit.measures=");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("        ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("lavaan 0.6-21 ended normally after 62 iterations");],
[],
[#NormalTok("  Estimator                                       DWLS");],
[#NormalTok("  Optimization method                           NLMINB");],
[#NormalTok("  Number of model parameters                        73");],
[#NormalTok("  Number of equality constraints                    26");],
[],
[#NormalTok("  Number of observations per group:                   ");],
[#NormalTok("    male                                          1309");],
[#NormalTok("    female                                        1969");],
[],
[#NormalTok("Model Test User Model:");],
[#NormalTok("                                              Standard      Scaled");],
[#NormalTok("  Test Statistic                               132.302     285.929");],
[#NormalTok("  Degrees of freedom                                37          37");],
[#NormalTok("  P-value (Unknown)                                 NA       0.000");],
[#NormalTok("  Scaling correction factor                                  0.468");],
[#NormalTok("  Shift parameter                                            3.361");],
[#NormalTok("    simple second-order correction                                ");],
[#NormalTok("  Test statistic for each group:");],
[#NormalTok("    male                                       128.746     128.746");],
[#NormalTok("    female                                     157.183     157.183");],
[],
[#NormalTok("Model Test Baseline Model:");],
[],
[#NormalTok("  Test statistic                             67359.884   36060.981");],
[#NormalTok("  Degrees of freedom                                42          42");],
[#NormalTok("  P-value                                           NA       0.000");],
[#NormalTok("  Scaling correction factor                                  1.869");],
[],
[#NormalTok("User Model versus Baseline Model:");],
[],
[#NormalTok("  Comparative Fit Index (CFI)                    0.999       0.993");],
[#NormalTok("  Tucker-Lewis Index (TLI)                       0.998       0.992");],
[#NormalTok("                                                                  ");],
[#NormalTok("  Robust Comparative Fit Index (CFI)                            NA");],
[#NormalTok("  Robust Tucker-Lewis Index (TLI)                               NA");],
[],
[#NormalTok("Root Mean Square Error of Approximation:");],
[],
[#NormalTok("  RMSEA                                          0.040       0.064");],
[#NormalTok("  90 Percent confidence interval - lower         0.032       0.057");],
[#NormalTok("  90 Percent confidence interval - upper         0.047       0.071");],
[#NormalTok("  P-value H_0: RMSEA <= 0.050                    0.990       0.000");],
[#NormalTok("  P-value H_0: RMSEA >= 0.080                    0.000       0.000");],
[#NormalTok("                                                                  ");],
[#NormalTok("  Robust RMSEA                                                  NA");],
[#NormalTok("  90 Percent confidence interval - lower                        NA");],
[#NormalTok("  90 Percent confidence interval - upper                        NA");],
[#NormalTok("  P-value H_0: Robust RMSEA <= 0.050                            NA");],
[#NormalTok("  P-value H_0: Robust RMSEA >= 0.080                            NA");],
[],
[#NormalTok("Standardized Root Mean Square Residual:");],
[],
[#NormalTok("  SRMR                                           0.031       0.031");],
[],
[#NormalTok("Parameter Estimates:");],
[],
[#NormalTok("  Parameterization                               Delta");],
[#NormalTok("  Standard errors                           Robust.sem");],
[#NormalTok("  Information                                 Expected");],
[#NormalTok("  Information saturated (h1) model        Unstructured");],
[],
[],
[#NormalTok("Group 1 [male]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("  ANX =~                                                                ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.012   67.869    0.000    0.836    0.836");],
[#NormalTok("    GAD2    (l.2_)    0.882    0.011   81.542    0.000    0.882    0.882");],
[#NormalTok("    GAD3    (l.3_)    0.850    0.012   71.785    0.000    0.850    0.850");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.011   76.928    0.000    0.869    0.869");],
[#NormalTok("    GAD5    (l.5_)    0.697    0.022   31.933    0.000    0.697    0.697");],
[#NormalTok("    GAD6    (l.6_)    0.697    0.019   36.636    0.000    0.697    0.697");],
[#NormalTok("    GAD7    (l.7_)    0.833    0.014   59.016    0.000    0.833    0.833");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok(" .GAD2 ~~                                                               ");],
[#NormalTok("   .GAD3    (t.3_)    0.096    0.013    7.227    0.000    0.096    0.388");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("   .GAD1    (n.1.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD2    (n.2.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD3    (n.3.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD4    (n.4.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD5    (n.5.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD6    (n.6.)    0.000                               0.000    0.000");],
[#NormalTok("   .GAD7    (n.7.)    0.000                               0.000    0.000");],
[#NormalTok("    ANX     (a.1.)    0.000                               0.000    0.000");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.034    3.886    0.000    0.133    0.133");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.040   28.312    0.000    1.144    1.144");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.049   31.881    0.000    1.569    1.569");],
[#NormalTok("    GAD2| (GAD2.1)    0.377    0.034   11.024    0.000    0.377    0.377");],
[#NormalTok("    GAD2| (GAD2.2)    1.235    0.042   29.498    0.000    1.235    1.235");],
[#NormalTok("    GAD2| (GAD2.3)    1.722    0.054   32.122    0.000    1.722    1.722");],
[#NormalTok("    GAD3| (GAD3.1)    0.125    0.034    3.681    0.000    0.125    0.125");],
[#NormalTok("    GAD3| (GAD3.2)    1.063    0.039   27.266    0.000    1.063    1.063");],
[#NormalTok("    GAD3| (GAD3.3)    1.540    0.049   31.140    0.000    1.540    1.540");],
[#NormalTok("    GAD4| (GAD4.1)   -0.040    0.034   -1.174    0.241   -0.040   -0.040");],
[#NormalTok("    GAD4| (GAD4.2)    0.905    0.037   24.690    0.000    0.905    0.905");],
[#NormalTok("    GAD4| (GAD4.3)    1.466    0.048   30.639    0.000    1.466    1.466");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000    0.564    0.564");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000    1.420    1.420");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000    1.974    1.974");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001   -0.113   -0.113");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000    1.128    1.128");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.368    0.000    1.772    1.772");],
[#NormalTok("    GAD7| (GAD7.1)    0.527    0.036   14.561    0.000    0.527    0.527");],
[#NormalTok("    GAD7| (GAD7.2)    1.400    0.044   31.796    0.000    1.400    1.400");],
[#NormalTok("    GAD7| (GAD7.3)    1.816    0.054   33.419    0.000    1.816    1.816");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    ANX     (p.1_)    1.000                               1.000    1.000");],
[#NormalTok("   .GAD1              0.301                               0.301    0.301");],
[#NormalTok("   .GAD2              0.221                               0.221    0.221");],
[#NormalTok("   .GAD3              0.278                               0.278    0.278");],
[#NormalTok("   .GAD4              0.244                               0.244    0.244");],
[#NormalTok("   .GAD5              0.514                               0.514    0.514");],
[#NormalTok("   .GAD6              0.515                               0.515    0.515");],
[#NormalTok("   .GAD7              0.306                               0.306    0.306");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD1              1.000                               1.000    1.000");],
[#NormalTok("    GAD2              1.000                               1.000    1.000");],
[#NormalTok("    GAD3              1.000                               1.000    1.000");],
[#NormalTok("    GAD4              1.000                               1.000    1.000");],
[#NormalTok("    GAD5              1.000                               1.000    1.000");],
[#NormalTok("    GAD6              1.000                               1.000    1.000");],
[#NormalTok("    GAD7              1.000                               1.000    1.000");],
[],
[],
[#NormalTok("Group 2 [female]:");],
[],
[#NormalTok("Latent Variables:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("  ANX =~                                                                ");],
[#NormalTok("    GAD1    (l.1_)    0.836    0.012   67.869    0.000    0.783    0.843");],
[#NormalTok("    GAD2    (l.2_)    0.882    0.011   81.542    0.000    0.826    0.864");],
[#NormalTok("    GAD3    (l.3_)    0.850    0.012   71.785    0.000    0.796    0.830");],
[#NormalTok("    GAD4    (l.4_)    0.869    0.011   76.928    0.000    0.814    0.849");],
[#NormalTok("    GAD5    (l.5_)    0.927    0.062   14.943    0.000    0.868    0.755");],
[#NormalTok("    GAD6    (l.6_)    0.859    0.045   19.209    0.000    0.804    0.729");],
[#NormalTok("    GAD7    (l.7_)    0.833    0.014   59.016    0.000    0.780    0.806");],
[],
[#NormalTok("Covariances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok(" .GAD2 ~~                                                               ");],
[#NormalTok("   .GAD3    (t.3_)    0.107    0.014    7.839    0.000    0.107    0.413");],
[],
[#NormalTok("Intercepts:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("   .GAD1    (n.1.)    0.388    0.040    9.618    0.000    0.388    0.417");],
[#NormalTok("   .GAD2    (n.2.)    0.231    0.043    5.391    0.000    0.231    0.242");],
[#NormalTok("   .GAD3    (n.3.)    0.233    0.041    5.675    0.000    0.233    0.243");],
[#NormalTok("   .GAD4    (n.4.)    0.271    0.040    6.809    0.000    0.271    0.282");],
[#NormalTok("   .GAD5    (n.5.)    0.076    0.065    1.161    0.246    0.076    0.066");],
[#NormalTok("   .GAD6    (n.6.)    0.005    0.045    0.115    0.909    0.005    0.005");],
[#NormalTok("   .GAD7    (n.7.)    0.267    0.047    5.633    0.000    0.267    0.276");],
[#NormalTok("    ANX     (a.1.)    0.000                               0.000    0.000");],
[],
[#NormalTok("Thresholds:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD1| (GAD1.1)    0.133    0.034    3.886    0.000    0.133    0.143");],
[#NormalTok("    GAD1| (GAD1.2)    1.144    0.040   28.312    0.000    1.144    1.231");],
[#NormalTok("    GAD1| (GAD1.3)    1.569    0.049   31.881    0.000    1.569    1.688");],
[#NormalTok("    GAD2| (GAD2.1)    0.377    0.034   11.024    0.000    0.377    0.394");],
[#NormalTok("    GAD2| (GAD2.2)    1.235    0.042   29.498    0.000    1.235    1.292");],
[#NormalTok("    GAD2| (GAD2.3)    1.722    0.054   32.122    0.000    1.722    1.800");],
[#NormalTok("    GAD3| (GAD3.1)    0.125    0.034    3.681    0.000    0.125    0.130");],
[#NormalTok("    GAD3| (GAD3.2)    1.063    0.039   27.266    0.000    1.063    1.109");],
[#NormalTok("    GAD3| (GAD3.3)    1.540    0.049   31.140    0.000    1.540    1.606");],
[#NormalTok("    GAD4| (GAD4.1)   -0.040    0.034   -1.174    0.241   -0.040   -0.042");],
[#NormalTok("    GAD4| (GAD4.2)    0.905    0.037   24.690    0.000    0.905    0.943");],
[#NormalTok("    GAD4| (GAD4.3)    1.466    0.048   30.639    0.000    1.466    1.528");],
[#NormalTok("    GAD5| (GAD5.1)    0.564    0.037   15.391    0.000    0.564    0.490");],
[#NormalTok("    GAD5| (GAD5.2)    1.420    0.048   29.369    0.000    1.420    1.234");],
[#NormalTok("    GAD5| (GAD5.3)    1.974    0.069   28.796    0.000    1.974    1.716");],
[#NormalTok("    GAD6| (GAD6.1)   -0.113    0.035   -3.270    0.001   -0.113   -0.103");],
[#NormalTok("    GAD6| (GAD6.2)    1.128    0.042   27.105    0.000    1.128    1.023");],
[#NormalTok("    GAD6| (GAD6.3)    1.772    0.058   30.368    0.000    1.772    1.607");],
[#NormalTok("    GAD7| (GAD7.1)    0.527    0.036   14.561    0.000    0.527    0.545");],
[#NormalTok("    GAD7| (GAD7.2)    1.400    0.044   31.796    0.000    1.400    1.447");],
[#NormalTok("    GAD7| (GAD7.3)    1.816    0.054   33.419    0.000    1.816    1.877");],
[],
[#NormalTok("Variances:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    ANX     (p.1_)    0.877    0.075   11.706    0.000    1.000    1.000");],
[#NormalTok("   .GAD1              0.251                               0.251    0.290");],
[#NormalTok("   .GAD2              0.232                               0.232    0.254");],
[#NormalTok("   .GAD3              0.287                               0.287    0.312");],
[#NormalTok("   .GAD4              0.258                               0.258    0.280");],
[#NormalTok("   .GAD5              0.570                               0.570    0.431");],
[#NormalTok("   .GAD6              0.570                               0.570    0.468");],
[#NormalTok("   .GAD7              0.329                               0.329    0.351");],
[],
[#NormalTok("Scales y*:");],
[#NormalTok("                   Estimate  Std.Err  z-value  P(>|z|)   Std.lv  Std.all");],
[#NormalTok("    GAD1              1.076    0.039   27.261    0.000    1.076    1.000");],
[#NormalTok("    GAD2              1.045    0.039   26.840    0.000    1.045    1.000");],
[#NormalTok("    GAD3              1.043    0.038   27.295    0.000    1.043    1.000");],
[#NormalTok("    GAD4              1.043    0.039   27.069    0.000    1.043    1.000");],
[#NormalTok("    GAD5              0.869    0.052   16.678    0.000    0.869    1.000");],
[#NormalTok("    GAD6              0.907    0.038   24.078    0.000    0.907    1.000");],
[#NormalTok("    GAD7              1.033    0.038   26.870    0.000    1.033    1.000");],));
]
]
== Step 6: Consider Next Steps
<step-6-consider-next-steps-1>
We have a lot to think about with our results for the GAD 7 scale. Is the fit dequate? Are the parameter estimates adequate? Is the level of non-invariance acceptable? The chi-square fit index of the final model is 285.929 with 37 degrees of freedom and a p \< .001. The RMSEA point estimate is slightly above our cutoff of .06, and the upper bound of the confidence interval is .071. However, the CFI, TLI, and SRMR are all excellent. We or other researchers could make an argument either way about the adequacy of fit.

Reading the values in the Std.all column, we see that the standardized loadings are strong in both groups. The majority of standardized item residuals for both groups are well below .50, with only two just over .50 in the male group. The GAD factor has significant variance, and, with a value of close to .40 in both groups, the error correlation between GAD2 and GAD3 is clearly appropriate. In summary, the parameter estimates of the model are good.

The non-invariance of two factor loadings is not desirable. With few clear guidelines in the literature about how much non-invariance is acceptable, it is up to researchers to make the argument for or against the validity of scores from scales with non-invariant parameters. There are three general options: (a) ignore the non-invariance; (b) model the non-invariance (i.e., keep the loadings free when using the scale), and (c) decide the meaning of scales scores from the two groups is too different to analyze the groups together in future studies. Using one admittedly arbitrary 20% cutoff for unacceptable non-invariance @dimitrov_2010, we could argue that 2 out of 28 (\~7%) non-invariant parameters is acceptable. Looking again at the standardized loadings, we might find justification for proceeding with the partially invariant model. In both groups, the loadings for GAD5 and GAD6 appear to be the lowest of the seven loadings. In addition to this similar pattern in the relative contribution of the two items to the meaning of the GAD scale, the difference in magnitude of the two loadings for males and females (.697 vs.~.755 for GAD5, and .697 vs.~729) does not appear excessively large, We might argue that the non-invariance is not severe enough to prevent us from analyzing scores from males and females together in the future.

== References
<references-4>
= Item Response Theory - Dichotomous Responses
<item-response-theory---dichotomous-responses>
== Introduction
<introduction-6>
Many of the scales used in applied research and practice are composed of items that use dichotomous response scales. Responses like true/false, yes/no, checked or not checked on a checklist, correct or incorrect on a knowledge test are common in measurement and all are considered dichotomous.

This vignette is designed to illustrate how item response theory (IRT) methods can be used to do a detailed analysis of dichotomous items @reise_2015. There are multiple IRT modelling frameworks useful for dichotomous responses (e.g., Rasch, 1-parameter logistic, 2-parameter logistc, 3-parameter logistic)@baker_kim_2017. We will use the 2-parameter logistic (2PL) framework in our example analysis.

== A Brief Overview of IRT
<a-brief-overview-of-irt>
Although Item Response Theory is referred to as a modern measurement theory, IRT concepts and methodology have evolved steadily since the early 1900s @baker_kim_2017. Briefly, IRT is a set of latent variable techniques designed to examine the process by which individuals respond to items in a measurement instrument @chalmers_2012@wirth_edwards_2007. As the name implies, IRT primarily focuses on attributes and characteristics of scale items. Typically, items analyzed in IRT models have categorical responses -- for example, dichotomous (yes/no) or polytomous (Likert-type) responses. Various IRT models have been developed for dichotomous and polytomous item responses @reise_2015@paek_cole_2020.

IRT modeling mathematically links each item to an underlying scale called theta. Theta is a foundational component of IRT -- it is the scale used to represent the latent trait of interest. In most instances, theta is expressed in a standard score form with a mean of zero (0) and a standard deviation of one (1) @baker_kim_2017. Further, #cite(<nugent_2017>, form: "prose") describes theta as a unit of measurement that can be thought of as a re-expression of the construct being measured by an instrument. For example, in this study, we conceptualized a student's theta level as her perception of eating risk expressed in the theta metric. A fundamental assumption of IRT is that a respondent has a location on theta that influences her responses to each item. For example, we assumed that a student who had a high perception of eating risk -- a high level of theta - would have a higher probability of endorsing a SCOFF item.

The basic product of the item-theta linking process is a set of parameter estimates that characterize the relationship between an item and theta. Types of item parameters vary by the IRT model employed but, in general, an item will have an a-parameter (sometimes referred to as a slope or discrimination parameter) which is an indicator of an item's ability to discriminate between different levels of theta and a b-parameter (sometimes referred to as a location or difficulty parameter) which is defined as the amount of theta it takes to have a .5 probability of responding at or above that threshold on a particular item @baker_kim_2017.

Once an acceptable model has been fit, model parameters can then be used to compute other useful IRT components such as item and scale information functions, conditional standard errors, and model-based estimates of respondent theta scores. Item and scale information and conditional standard errors are mathematically related and lead to an understanding about how precisely model-based respondent theta scores are estimated @reise_2015.

== The Scale
<the-scale>
This vignette is based on an article that reports on an examination of the psychometric properties of the SCOFF Questionnaire in a high school population @bean_2019. The SCOFF Questionnaire is an eating disorder screening instrument that is very popular in applied and research settings. Although it was developed for use in adult populations, it is frequently recommended for use with children and adolescents @rindahl_2017.

The SCOFF Questionnaire items are:

+ Do you make yourself sick because you feel uncomfortably full?
+ Do you worry you have lost control over how much you eat?
+ Have you recently lost more than fourteen pounds in a three-month period?
+ Do you believe yourself to be fat when others say you are too thin?
+ Would you say that food dominates your life?

The response categories are #emph[Yes] and #emph[No]. The scoring rule for the scale is straightforward --- it is a count of the number of items endorsed with score range of 0 to 5. The scale developers suggest that any respondent with a score \>= 2 is at risk of having an eating disorder.

== The Analysis
<the-analysis>
We follow a structured approach to our analysis composed of the following steps:

+ Assess data
+ Assess IRT assumptions
+ Assess model and item fit
+ Examine parameter estimates
+ Examine and interpret plots
+ Compute and interpret scores
+ Draw conclusions

== Preliminaries: Load Packages and Data File
<preliminaries-load-packages-and-data-file>
We use the #emph[mirt] package @chalmers_2012, the #emph[psych] package @revelle_2025, and the #emph[mokken] @mokken_2012 package for the analysis. We use the #emph[library] function to load them.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(mirt)");],
[#FunctionTok("library");#NormalTok("(psych)");],
[#FunctionTok("library");#NormalTok("(mokken)");],));
]
The SCOFF data file is in a comma separated values (.csv) format and is loaded with the #strong[read.csv] function. The #strong[file = "scoff.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that it is a comma delimited file.

The SCOFF items are in the first five columns so we select those columns with the second command. We select the first five columns with the #strong[data\[c(1:5)\]] code and assign them to an object called #strong[scoff]. The #strong[\<-] is called the assignment operator in R and is used frequently (it is sort of an #strong[\=] sign). We refer to the #strong[scoff] object in various steps that follow.

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"scoff.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#NormalTok("scoff ");#OtherTok("<-");#NormalTok(" data[");#FunctionTok("c");#NormalTok("(");#DecValTok("1");#SpecialCharTok(":");#DecValTok("5");#NormalTok(")]");],));
]
== Step 1: Assess Data
<step-1-assess-data>
Once the data file is loaded, we use the R #emph[apply] function to do a quick look at response frequencies. This examination will tell us if we have sufficient numbers of responses in each category to continue with the analysis. The arguments for this are as follows: #strong[X = scoff] designates the data file, #strong[MARGIN = 2] indicates we want a column summary, and #strong[FUN = table] indicates we want results to be displayed in a table.

#block[
#Skylighting(([#FunctionTok("apply");#NormalTok("(");#AttributeTok("X =");#NormalTok(" scoff, ");],
[#NormalTok("      ");#AttributeTok("MARGIN =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("      ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  Item.1 Item.2 Item.3 Item.4 Item.5");],
[#NormalTok("0   3017   2618   2888   2745   2893");],
[#NormalTok("1    339    738    468    611    463");],));
]
]
Because we have a large number of respondents (N = 3356) in the study, it looks like there is a sufficient number of respondents in each category.

In the next step, we use the #emph[itemstats] function from the #emph[mirt] package to take a closer look at our data. The code for this analysis is shown below. In the first line, we create an object called #strong[istats] using the #emph[itemstats] function. We specify the scoff data set (#strong[data = scoff]) and ask for total score tables (#strong[ts.tables = TRUE]).

#block[
#Skylighting(([#NormalTok("istats ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("itemstats");#NormalTok("(");#AttributeTok("data =");#NormalTok(" scoff, ");#AttributeTok("ts.tables =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
We then view output from the #strong[istats] object as follows. First, we look at the frequency distribution of the sum score for our sample. Well over half of the respondents (N = 1957) did not endorse any item, and an additional 712 respondents endorsed only one item. Thus, 2669 respondents (79.5%) of the respondents were not experiencing eating disorder risk.

#block[
#Skylighting(([#NormalTok("istats");#SpecialCharTok("$");#NormalTok("total.score_frequency");],));
#block[
#Skylighting(([#NormalTok("        0   1   2   3  4  5");],
[#NormalTok("Freq 1957 712 375 177 49 86");],));
]
]
Next, we look at the summary statistics for the sum score. The mean of this distribution is .78 and the standard deviation is 1.18 suggesting that the data are skewed (you can actually tell it is skewed by looking at the frequencies). Coefficient alpha is .67.

#block[
#Skylighting(([#NormalTok("istats");#SpecialCharTok("$");#NormalTok("overall");],));
#block[
#Skylighting(([#NormalTok("    N mean_total.score sd_total.score ave.r  sd.r alpha SEM.alpha");],
[#NormalTok(" 3356             0.78          1.183  0.29 0.086 0.669     0.681");],));
]
]
Finally, we look at individual items statistics. Looking first at the means, we see the relatively rare nature of eating disorder risk. The means are actually the proportion of respondents who answered yes to a question. For example, for Item 1, 10 percent of the respondents said they make themselves sick because they feel uncomfortably full. Similarly, 22 percent worry they have lost control over how much they eat. The next two columns present item correlations with the total score. In the first column, the item is included in the scale, and in the second column it is excluded. Item 3 - Have you recently lost more than fourteen pounds in a three-month period? - has slightly lower values than the other items suggesting it is not as highly correlated. Finally, the last column is the change in alpha if the item is removed. Item 3 shows that alpha would increase substantially if the item was dropped.

#block[
#Skylighting(([#NormalTok("istats");#SpecialCharTok("$");#NormalTok("itemstats");],));
#block[
#Skylighting(([#NormalTok("          N K  mean    sd total.r total.r_if_rm alpha_if_rm");],
[#NormalTok("Item.1 3356 2 0.101 0.301   0.652         0.465       0.605");],
[#NormalTok("Item.2 3356 2 0.220 0.414   0.737         0.497       0.581");],
[#NormalTok("Item.3 3356 2 0.139 0.346   0.555         0.300       0.669");],
[#NormalTok("Item.4 3356 2 0.182 0.386   0.687         0.444       0.608");],
[#NormalTok("Item.5 3356 2 0.138 0.345   0.648         0.424       0.617");],));
]
]
== Step 2: Assess IRT Assumptions
<step-2-assess-irt-assumptions>
IRT model development and testing requires attention to four assumptions: monotonicity, unidimensionality, local independence, and the specification of a correct model @demars_2010@embretson_2025.

- Monotonicity: The probability of a positive response consistently increases as the level of the latent trait increases.
- Unidimensionality: A single, dominant latent trait explains the correlations between item responses
- Local independence: LD refers to the assumption that items should be uncorrelated after controlling for the effect of the latent trait. Large correlations for residuals mean that something other than the latent trait is influencing relationships between items.
- Correct Model: Finally, there is an assumption that the correct model has been fit to the data. Obtaining a correct model is fundamental to the accurate interpretation of item parameters and the assessment of scale performance.

=== Monotonicity
<monotonicity>
We use the #strong[check.monotonicity] function in the #strong[mokken] package to assess this assumption. We create a #strong[mono] object and print it with the #strong[summary] function. We are primarily interested in the \#vi column which lists the number of monotonicity violations found. We see in the table that item violations were all zero.

#block[
#Skylighting(([#NormalTok("mono ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("check.monotonicity");#NormalTok("(scoff)");],
[#FunctionTok("summary");#NormalTok("(mono)");],));
#block[
#Skylighting(([#NormalTok("       ItemH #ac #vi #vi/#ac maxvi sum sum/#ac zmax #zsig crit");],
[#NormalTok("Item.1  0.42   3   0       0     0   0       0    0     0    0");],
[#NormalTok("Item.2  0.43   3   0       0     0   0       0    0     0    0");],
[#NormalTok("Item.3  0.25   3   0       0     0   0       0    0     0    0");],
[#NormalTok("Item.4  0.36   3   0       0     0   0       0    0     0    0");],
[#NormalTok("Item.5  0.34   3   0       0     0   0       0    0     0    0");],));
]
]
Next, we use rest-score graphs to present a visualization helpful in the evaluation the monotonicity assumption. We do a graph for each item.

In a rest-score graph:

- The x-axis represents the rest score (the sum score of all items except the item of interest), which serves as an estimate of the person's location on the underlying latent trait.
- The y-axis represents the probability of a correct/endorsed response) for that specific item within different rest score groups.

The assumption of monotonicity requires that this graphed function is non-decreasing; that is, as a person's latent trait (rest score) increases, the probability of endorsing the item (or getting it correct) should also increase or stay the same. Non-monotonicity (e.g., a dip in the curve) indicates a potential problem with the item, as it suggests that individuals with higher theta scores are less likely to endorse the item than those with lower scores in a certain range.

To generate the graphs, we use the #strong[plot] function in the #emph[mokken] package with the following arguments:

- #strong[x = mono] is the object we created using the #strong[check.monotonicity] function above
- #strong[curves = "IRF"] indicates that we want an item response function
- #strong[items = ] indicates which item is to be used in that plot
- #strong[plot.ci = TRUE] indicates we want confidence envelops
- #strong[ask = FALSE] turns off the interactive features of the plot function

#block[
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("3");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("4");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("5");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
]
#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#box(image("IRT1_files/figure-typst/unnamed-chunk-9-1.svg", width: 100.0%))

],
  rect(stroke: none, width: 100%)[
#box(image("IRT1_files/figure-typst/unnamed-chunk-9-2.svg", width: 100.0%))

],
)
#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#box(image("IRT1_files/figure-typst/unnamed-chunk-9-3.svg", width: 100.0%))

],
  rect(stroke: none, width: 100%)[
#box(image("IRT1_files/figure-typst/unnamed-chunk-9-4.svg", width: 100.0%))

],
)
#grid(
columns: (1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#box(image("IRT1_files/figure-typst/unnamed-chunk-9-5.svg", width: 100.0%))

],
)
We see in the above graphs that the line steadily increases over rest score grouping. This is exactly what we want to see --- that there is a positive increasing relationship between the item response function and the rest score groups. We conclude that the monotonicity assumption for our scale items is met.

=== Unidimensionality
<unidimensionality>
We use the #emph[unidim] function in the #emph[psych] package to assess unidimensionality. The #strong[key = scoff] argument tells unidim to use the five scoff items and the #strong[cor = "tet"] argument tells unidim to use tetrachoric correlations which are appropriate for dichotomous items.

#block[
#Skylighting(([#FunctionTok("unidim");#NormalTok("(");#AttributeTok("key =");#NormalTok(" scoff, ");],
[#NormalTok("       ");#AttributeTok("cor =");#NormalTok(" ");#StringTok("\"tet\"");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("A measure of unidimensionality ");],
[#NormalTok(" Call: unidim(keys = scoff, cor = \"tet\")");],
[],
[#NormalTok("Unidimensionality index = ");],
[#NormalTok("       u      tau    rho_c    alpha     av.r median.r      CFI      ECV ");],
[#NormalTok("    0.94     0.95     0.99     0.84     0.52     0.56     0.88     0.82 ");],
[#NormalTok("   F1/F2      MAP ");],
[#NormalTok("    3.91     0.10 ");],
[],
[#NormalTok("unidim adjusted index reverses negatively scored items.");],
[#NormalTok("alpha    Based upon reverse scoring some items.");],
[#NormalTok("average and median  correlations are based upon reversed scored items");],));
]
]
In this output, we are primarily interested in the 'u' index. This index has a range of 0 - 1.0 with a higher value corresponding to a higher level of unidimensionality. Given our obtained value of u = .93, we conclude our items are unidimensional.

=== Local Independence
<local-independence>
Although there are several indices available for assessing local independence, we will focus on standardized residual correlations. The following explains some of the details:

- Residuals: In a IRT model, residuals represent the discrepancy between observed item responses and expected responses based on the model. They indicate how well the model fits the data for each individual on each item.
- Standardized residuals: Standardizing residuals involves dividing each raw residual by its estimated standard deviation. This makes the residuals unitless and allows for easier comparison across different items and individuals.
- Correlations: The correlations between these standardized residuals are then calculated. High positive correlations suggest that if a person does unexpectedly well on one item, they are also likely to do unexpectedly well on another item. Conversely, high negative correlations suggest that if a person does unexpectedly well on one item, they are likely to do unexpectedly poorly on another.
- Local Independence: These residual correlations are a key indicator of local dependence. Local in dependence refers to the situation where the responses to two or more items are related beyond what is explained by the overall latent trait.

The commands to do this analysis are shown below. First, We create an R object - #strong[mod1] - as a function of the #emph[mirt] call. In that call we ask #emph[mirt] to use the scoff items (#strong[data = scoff]) to compute a one factor (#strong[model = 1]) 2-parameter logistic model (#strong[itemtype = "2PL"]) with standard errors (#strong[SE = TRUE]). The #strong[verbose = FALSE] arguments means we do not want the estimation cycles shown in the output. The second command calls the #emph[residuals] function and asks it to use the mod1 object (#strong[obj = mod1]) for computations of LD values (#strong[type = 'LD']) and standardized residual correlations. Although we specify the LD measures, we are mainly interested in the standardized residual correlations that are produced by default using the "LD" argument.

#block[
#Skylighting(([#NormalTok("mod1 ");#OtherTok("<-");#NormalTok(" (");#FunctionTok("mirt");#NormalTok("(");#AttributeTok("data =");#NormalTok(" scoff, ");],
[#NormalTok("              ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("itemtype =");#NormalTok(" ");#StringTok("'2PL'");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok("))");],
[#FunctionTok("residuals");#NormalTok("(");#AttributeTok("obj =");#NormalTok(" mod1, ");],
[#NormalTok("          ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"LD\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("LD matrix (lower triangle) and standardized residual correlations (upper triangle)");],
[],
[#NormalTok("Upper triangle summary:");],
[#NormalTok("   Min. 1st Qu.  Median    Mean 3rd Qu.    Max. ");],
[#NormalTok(" -0.061  -0.020  -0.001   0.005   0.028   0.100 ");],
[],
[#NormalTok("       Item.1 Item.2 Item.3 Item.4 Item.5");],
[#NormalTok("Item.1        -0.024  0.100  0.003 -0.006");],
[#NormalTok("Item.2  1.955        -0.061  0.009  0.034");],
[#NormalTok("Item.3 33.842 12.367         0.041 -0.008");],
[#NormalTok("Item.4  0.032  0.271  5.662        -0.039");],
[#NormalTok("Item.5  0.112  3.817  0.191  5.196       ");],));
]
]
As noted, in this output we are primarily interested in the standardized residual correlations shown in the upper triangle (above the diagonal). Summary measures for the 10 pairwise residual correlations are as follows: min = -.06, max = .10, and Mean = .01. Measurement researchers suggest that a residual correlation greater than .20 should be flagged as possible violation of local dependence. Using that rule, we determined there was no evidence of violations of this assumption.

== Step 3: Assess Model, Item, and Person Fit
<step-3-assess-model-item-and-person-fit>
Once we determine that the first three assumptions have been met, we can then examine model, item, and person fit. (Recall that fitting the appropriate model is the fourth assumption).

=== Model Fit
<model-fit>
We assess model fit using four recommended measures: M2, RMSEA2, standardized root mean square residual (SRMR), and comparative fit index (CFI).

- M2 is a limited information fit index developed specifically for dichotomous response data @olivares_joe_2006. It is a chi-square type measure and is, therefore, susceptible to sample size in its interpretation. The main problem with interpreting M2 when using large samples is that the test can be overly sensitive, leading to statistically significant results even when the observed differences are not practically significant.
- A better measure is to use the M2-based root mean square error of approximation (RMSEA2) fit index. Unlike the M2 index, RMSEA2 is not effected by sample size and, importantly, is considered an effect size with confidence intervals. #cite(<maydeu_joe_2014>, form: "prose") recommend the following RMSEA2 cutoffs: \<= .08 for adequate fit and \<= .05 for close fit.
- The standardized root mean square residual is a measure of model fit that assess the average difference between the observed and expected (model implied) correlations in a data set. It essentially quantifies the discrepancy between the data and the model predictions, with lower values indicating a better fit. #cite(<maydeu_joe_2014>, form: "prose") recommend the following SRMR cutoffs: \<= .05 for adequate fit and \<= .027 for close fit.
- The Comparative Fit Index (CFI) is a goodness-of-fit index that assesses how well a proposed model fits the data, compared to a baseline model (an independence or null model). It ranges from 0 to 1, with higher values indicating a better fit. Values \>= .95 are considered indicative of good fit @hu_bentler_1999.

The commands to assess model fit are shown below. We call the #emph[M2] function, ask it to use the mod1 object (#strong[obj = mod1]) to compute the M2 index (#strong[type = "M2"]) and related indexes.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("5");#NormalTok(")");],
[#FunctionTok("M2");#NormalTok("(");#AttributeTok("obj =");#NormalTok(" mod1, ");],
[#NormalTok("   ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"M2\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("          M2 df p RMSEA RMSEA_5 RMSEA_95 SRMSR   TLI   CFI");],
[#NormalTok("stats 104.23  5 0 0.077   0.064     0.09 0.053 0.935 0.967");],));
]
]
Values for our fit measures were: M2 = 104.23(5), p \< .00, RMSEA2 = .08 (95% CI \[.06, .09\]), SRMSR = .05, and CFI = .97. The RMSEA2 index fell in the range of adequate fit (\<= .08), the SRMSR also fell in the range of an adequately fitting model (\<= .05), and the CFI exceeded the recommended cut-off of .95 which indicates acceptable model fit. Taken together, we concluded our various fit indexes suggest we have a plausible model.

=== Item Fit
<item-fit>
Our second area of fit interest is to assess how well each item fits the model. Poorly fitting items in IRT models can lead to inaccurate theta score estimates, misclassifications if a scale is used to classify respondents, and compromised scale validity.

For this assessment, we use a recommended index -- the #emph[S-X2] index. This index is specifically designed to be used with dichotomous items @orlando_thissen_2000.

Since #emph[S-X2] is a chi-square, it suffers from the same problem discussed above with the M2 index. When using large samples, #emph[S-X2] is overly sensitive, meaning that it will find item misfit (a significant p-value) more as a function of sample size than actual misfit. What we are looking for in an item fit index is a p-value \>= to .05 (in effect, we want to see non-significant p-values).

To aid in the interpretation of item misfit, #emph[mirt] computes an #emph[RMSEA] value which can be used to assess degree of item fit. We can use the cutoffs listed above where values \<= .08 are considered evidence of acceptable item fit.

#block[
#Skylighting(([#FunctionTok("itemfit");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1)");],));
#block[
#Skylighting(([#NormalTok("    item   S_X2 df.S_X2 RMSEA.S_X2 p.S_X2");],
[#NormalTok("1 Item.1  1.540       2      0.000  0.463");],
[#NormalTok("2 Item.2  8.021       2      0.030  0.018");],
[#NormalTok("3 Item.3 23.610       2      0.057  0.000");],
[#NormalTok("4 Item.4  7.461       2      0.029  0.024");],
[#NormalTok("5 Item.5 15.613       2      0.045  0.000");],));
]
]
All RMSEA values are \<= .08 indicating that each item had an adequate fit with the model.

=== Person Fit
<person-fit>
Person fit in IRT assesses how well an individual's response pattern matches what the IRT model predicts. It can identify inconsistent respondent behaviors like random guessing or faking to ensure test validity, and by using statistics that flag unusual response sequences.@felt_2017@jones_2023

The core concepts of person fit are as follows:

- #strong[Model-Data Congruence:] Person fit checks if an individual's responses align with expected probabilities given their estimated theta
- #strong[Detects Aberrant Response Behavior:] It detects aberrant response behavior due to guessing or careless errors, faking or misinterpretation, inconsistent responding, or extreme responding (e.g., straight lining).
- #strong[Method Effects:] Finally, person fit is an excellent tool for detecting method effects in social and psychological surveys.

We assessed person fit using the following code. We used the #strong[personfit] function with the #strong[x = mod1], #strong[method = "EAP"] scoring method, and #strong[stat.only = FALSE] arguments to create the #strong[pfit] object. We sorted the output with the #strong[sorted.dat \<- pfit\[order(pfit\$Zh),\]] and listed the first 20 records with the #strong[head(sorted.dat,20)] function and the last 20 records with the #strong[tail(sorted.dat,20)] function.

#block[
#Skylighting(([#NormalTok("pfit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("personfit");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("                  ");#AttributeTok("method =");#NormalTok(" ");#StringTok("\"EAP\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("stats.only =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#NormalTok("sorted.dat ");#OtherTok("<-");#NormalTok(" pfit[");#FunctionTok("order");#NormalTok("(pfit");#SpecialCharTok("$");#NormalTok("Zh),]");],
[#FunctionTok("head");#NormalTok("(sorted.dat,");#DecValTok("20");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("     Item.1 Item.2 Item.3 Item.4 Item.5 outfit z.outfit  infit z.infit      Zh");],
[#NormalTok("255       1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1043      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1550      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1766      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1782      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1926      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("1928      1      0      1      0      1 2.2196   2.3695 2.0934  2.3868 -2.9686");],
[#NormalTok("2820      1      0      1      1      1 2.0939   2.1996 1.8091  2.2697 -2.7003");],
[#NormalTok("158       1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("160       1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1039      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1041      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1770      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1776      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1915      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1918      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("1927      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("2405      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("2802      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],
[#NormalTok("2817      1      0      1      1      0 2.0366   2.0546 1.9132  2.0517 -2.4454");],));
]
#Skylighting(([#FunctionTok("tail");#NormalTok("(sorted.dat,");#DecValTok("20");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("     Item.1 Item.2 Item.3 Item.4 Item.5  outfit z.outfit   infit z.infit     Zh");],
[#NormalTok("3115      0      1      0      1      1 0.63154 -0.96124 0.67520 -1.1070 1.0303");],
[#NormalTok("3169      0      1      0      1      1 0.63154 -0.96124 0.67520 -1.1070 1.0303");],
[#NormalTok("3208      0      1      0      1      1 0.63154 -0.96124 0.67520 -1.1070 1.0303");],
[#NormalTok("1049      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1052      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1055      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1211      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1388      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1933      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("1934      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2124      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2424      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2425      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2427      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2428      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("2821      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("3025      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("3042      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("3094      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],
[#NormalTok("3332      1      1      0      1      1 0.43822 -0.50168 0.52938 -1.2926 1.0383");],));
]
]
In this output we are interested the the zH value @drasgow_1985. This value measures how unusual a person's response pattern is compared to what is expected by the fitted model. A large absolute zH value, say beyond 3, signals atypical behavior (faking, guessing, misunderstanding), while values near zero (like 0.5, 1.5) suggest the person fits the model well, that is, indicating responding consistent with the model. Because zH is a standardized z-score it can have either a negative or positive value. In some applications (e.g., testing), a positive high value (\> 3) indicates a response pattern that is over-fitted (e.g., straight-lining) whereas a large negative values (\< 3) suggests under-fitting (e.g., random responding, or highly atypical patterns reflecting carelessness).

Using a cutoff value of 3 as a threshold for Zh, the sorted output above indicates we have reasonable response patterns, that is, there does not appear to be any patterns that we should flag as concerning.

== Step 4: Examine Item Parameter Estimates
<step-4-examine-item-parameter-estimates>
=== IRT parameters
<irt-parameters>
Now that we have determined that model assumptions have been met and that we have good model and item fit to the data, we can examine and interpret item parameters. In a 2PL model, two types of parameters are estimated:

- First, an a-parameter (slope or discrimination parameter) in a 2PL model is a measure of how well an item differentiates respondents with different levels of the latent trait. Larger values are better at differentiating values of theta. An a-parameter also can be interpreted as an indicator of the strength of a relationship between and item and the latent trait, with higher larger values corresponding to stronger relationships.

- Also, one b-parameter (threshold or location parameters) is estimated in a 2PL model. The b-parameter is interpreted as the point on theta where a respondent has a .5 probability of endorsing the item. A b-parameters is expressed in theta units (standard normal z-scores) so a negative sign indicates that the parameter falls below the mean (= 0) on the theta scale and a positive value indicates that a parameter falls above the mean.

Listing IRT parameters is straightforward. The call to the #emph[coef] function specifying the #strong[obj = mod1], #strong[IRTpars = TRUE], and #strong[simplify = TRUE] gives us a table of parameter estimates. (Note we create a parms object and the use the parms\$items to subset the listing).

#block[
#Skylighting(([#NormalTok("parms ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("coef");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1, ");],
[#NormalTok("              ");#AttributeTok("IRTpars =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("simplify =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#NormalTok("parms");#SpecialCharTok("$");#NormalTok("items");],));
#block[
#Skylighting(([#NormalTok("            a       b g u");],
[#NormalTok("Item.1 2.1465 1.64765 0 1");],
[#NormalTok("Item.2 3.0146 0.88824 0 1");],
[#NormalTok("Item.3 1.0077 2.13123 0 1");],
[#NormalTok("Item.4 1.8512 1.23818 0 1");],
[#NormalTok("Item.5 1.9408 1.46115 0 1");],));
]
]
The estimated parameters are shown above. These parameters require some explanation. Up to four parameters can be estimated for dichotomous items, depending on the model used. As the name implies, for our 2-parameter logistic (2PL) model there are two parameters estimated for each item --- an a-parameter and a b-parameter (discussed above). For a 3-parameter logistic (3PL) model, in addition to the a-parameter and b-parameter, a g-parameter is estimated. This parameter is typically referred to as a guessing parameter and is used most often in analyzing academic testing information. Finally, the u-parameter is called the upper asymptote and represents the maximum probability of a correct response for an item, even for individuals with very high ability. In the estimation process for a 2PL model, g is set to 0 and u is set to 1 (as shown in the output).

In our study, the a-parameters (slopes) ranged from 1.01 for Item 3 (the least discriminating item) to 3.01 for Item 2 (the most discriminating item). Using a framework for interpreting slope parameters recommended by Baker and Kim @baker_kim_2017, we consider estimates for Item 1, Item 2, Item 4, and Item 5 to be very high in their ability to differentiate respondents with different levels of eating disorder risk. The estimate for Item 3 was considered to have a moderate capacity to differentiate respondents with different levels of risk.

A b-parameter (location) also is listed for each item. Recall that the b-parameter parameter represents the point on the θ scale where a respondent has a .5 probability of endorsing that item. Thus, a respondent would have less eating risk (corresponding to a value of .89 on the theta scale) to have a .5 probability of endorsing Item 2 compared to the eating risk it would take to have a .5 probability of endorsing Item 3 (corresponding to a value of 2.13 on the theta scale). Location values for the three remaining items can be similarly interpreted.

=== Standardized Factor Loadings
<standardized-factor-loadings>
It is also possible to use the #emph[summary] function in #emph[mirt] to extract standardized factor loadings for each item. A few comments are in order here. IRT is a form of confirmatory item factor analysis. @chalmers_2012@wirth_edwards_2007. In IRT 2PL models, the item a-parameter is conceptually equivalent to the factor loading in a latent factor model (like ours). These factor loadings can be interpreted like any standardized loadings in a CFA analysis, they are correlations between items and factors.

The #emph[summary] function is straightforward - we specify the #strong[object = mod1] and #strong[SE = FALSE] to suppress SE output (if you want standard errors specify \*\*SE = TRUE).

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1,");],
[#NormalTok("        ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("          F1    h2");],
[#NormalTok("Item.1 0.784 0.614");],
[#NormalTok("Item.2 0.871 0.758");],
[#NormalTok("Item.3 0.509 0.260");],
[#NormalTok("Item.4 0.736 0.542");],
[#NormalTok("Item.5 0.752 0.565");],
[],
[#NormalTok("SS loadings:  2.739 ");],
[#NormalTok("Proportion Var:  0.548 ");],
[],
[#NormalTok("Factor correlations: ");],
[],
[#NormalTok("   F1");],
[#NormalTok("F1  1");],));
]
]
All of our loadings exceeded a practically significant cutoff value of .50. If you compare the loadings to the a-parameter coefficients, you will see that they similarly rank the items in terms of the ability to differentiate between respondents with different levels of eating risk. Item 2 is clearly most discriminating in both instances, and Item 3 is the least discriminating. Communalities (h2) represent the proportion of an item's variance explained by the factor. Item 3 has a comparatively small amount of variance explained (h2 = .26) by the factor. Finally, the SS loadings value of 2.74 is the sum of the squared loadings (the maximum value would be 5.00). The proportion var is the proportion of total variance accounted for by the items. It can be interpreted as: 54.8% of the total variance is explained by the five items.

== Step 5: Examine and Interpret Various Plots
<step-5-examine-and-interpret-various-plots>
A strength of IRT is the ability to visually examine item and scale characteristics using various plots. These plots display how each item and the total scale relate to the latent trait across trait values.

In this vignette, we explore item and scale latent trait relationships using:

- Item characteristic curves
- Item information curves
- Scale information and conditional standard error curves
- Conditional reliability curve
- Scale characteristic curve

=== Item characteristic curves
<item-characteristic-curves>
The relationship between each item and theta is graphically presented by the item characteristic curves (ICCs) shown below (they are also called trace lines). These ICCs trace the increasing monotonic relationship between theta and the probability of responding to an item using a cumulative logistic function. It is a smooth S-curve which shows the probability of not endorsing an item is near 0 at low levels of theta and steadily increases to 1.0 as theta increases.

Plot commands in #emph[mirt] are extensive. The package primarily uses a graphics library called #emph[lattice] graphics and the plot commands function as a wrapper for #emph[lattice] (make it easier to use). The commands shown below create the ICC plots. The plot function for these plots use the following arguments:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'trace'] indicates it should plot ICCs
- #strong[facet\_items = FALSE] means to overlay ICCs on one plot
- #strong[main = "Item Characteristic Curves"] is the plot title
- #strong[auto.key = list(columns = 1, space = 'right')] are for the legend
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'trace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Item Characteristic Curves\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("auto.key=");#FunctionTok("list");#NormalTok("(");#AttributeTok("columns =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("space =");#NormalTok(" ");#StringTok("'right'");#NormalTok("),");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT1_files/figure-typst/unnamed-chunk-17-1.svg"))]
It is interesting to examine how 2PL model parameters define the trace lines shown in item ICCs. For example, the ICC for Item 2 is located lower on theta (b = .89) than the other items, which indicates that it takes less eating risk to endorse this item. Further, it has the steepest slope (slope parameter = 3.02) which indicates that it has the strongest relationship with eating disorder risk (is the most discriminating item). On the other hand, the location parameter for Item 3 (b = 2.13) places it higher on theta than the other items, which indicates that it takes a higher level of eating disorder to endorse it. It also has the shallowest slope (slope parameter = 1.01) which means that it has the weakest relationship with eating disorder risk (it is the least discriminating item).

Overall, the ICCs indicated that item location parameters and slopes were concentrated in approximately the +.5 ≤ theta ≤ +2.5 range. This pattern is not uncommon in scales designed for clinical or screening use @reise_haviland_2005. We expected that it would take a higher theta level (more eating risk) to endorse an item designed to detect that risk. Our location parameters indicated that this was the case for our items.

=== Item information curves
<item-information-curves>
Information is a statistical concept that refers to the ability of an item to accurately estimate scores on theta. Item level information is a measure of how well an item contributes to score estimation precision, with higher levels of information leading to more accurate score estimates.

The commands shown below create the IIC plots:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'infotrace'] indicates it should plot item information curves
- #strong[facet\_items = TRUE] means to display ICCs on separate plots
- #strong[main = "Item Information Curves"] is the plot title
- #strong[as.table = TRUE] puts items in order in the table
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infotrace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Item Information Curves\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT1_files/figure-typst/unnamed-chunk-18-1.svg"))]
Item information is visually displayed in the IICs shown above. Each IIC curve is mathematically defined as a function of an item's location parameter, discrimination parameter, and theta scores. Thus, there was a direct relationship between item information presented in an item's IIC and the location and discrimination parameters of our 2PL model discussed above. The location of the peak of each curve is defined by that item's location parameter; the height of the curve is a function of that item's slope parameter. For example, the high peak curve for Item 2 showed that it was the most informative item in the scale and the actual peak of the curve was located at its location parameter (b = .89). On the other hand, Item 3 was the least informative item in as indicated by its shallow curve with a peak at its location parameter (b = 2.13).

=== Scale information and conditional standard errors
<scale-information-and-conditional-standard-errors>
One particularly helpful IRT feature is that information for individual items can be summed to form a scale information function. A scale information function is a summary of how well items, overall, provide statistical information about the latent trait. Further, scale information values can be used to compute conditional standard errors which indicate how precisely scores can be estimated across different values of theta.

The commands shown below create the scale information and standard errors plots:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'infoSE'] indicates it should plot information and SEs
- #strong[main = "Information and Standard Errors"] is the plot title
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infoSE'");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Scale Information and Standard Errors\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT1_files/figure-typst/unnamed-chunk-19-1.svg"))]
The relationship between scale information and conditional standard errors is illustrated above. The solid blue line represents the scale information function. The overall scale provided the most information in the +.5 ≤ theta ≤ +2.5 range. The red line provides a visual reference about how estimate precision varies across theta with smaller values corresponding to better estimate precision. Because conditional standard errors mathematically mirror the scale information curve, estimated score precision was best in the +.5 ≤ theta ≤ +2.5 range.

=== Conditional reliability
<conditional-reliability>
IRT approaches the concept of scale reliability differently than the traditional classical test theory approach using, say, coefficient alpha. The CTT approach assumes that scale reliability is based on a single alpha value that applies to all scores. With IRT, however, reliability is considered as being conditional on values of theta, that is, each estimated theta value has its own reliability coefficient. The relationship between conditional reliability and theta is best understood in a plot.

The commands shown below create the conditional reliability plot:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'rxx'] indicates it should plot conditional reliability
- #strong[main = "Information and Standard Errors"] is the plot title
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'rxx'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Conditional Reliability\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT1_files/figure-typst/unnamed-chunk-20-1.svg"))]
The concept of conditional reliability is illustrated in the above plot. You can see reliability is relatively poor at the low end of the theta scale. It starts to increase at theta = -1, increases to peak at about theta = +1, and then starts to slowly decrease at higher theta values. We should note and emphasize that the conditional reliability curve is mathematically related to both scale information and conditional standard errors through simple transformations. Because of this relationship, score estimates are most reliable in the +.5 ≤ theta ≤ +2.5 range.

Although the examination of the conditional reliability of a scale is important, examining single-value reliability coefficients can provide insights into item-scale relationships. For example, we saw that coefficient alpha = .67 for the scale. Alpha is a measure of internal consistency reliability where a cutoff of .70 is frequently recommended for an acceptably reliable scale.

Two other measures of reliability are available in #emph[mirt] --- marginal reliability and empirical reliability. In IRT, marginal reliability is a measure of the consistency or precision of a scale as a whole across the range of the latent trait. It is, in effect, the average of the conditional reliability estimates across theta in the conditional model plotted above. It is reported as a single coefficient with a possible value range between 0 and 1. It can be interpreted as the percent of variance in observed scores due to true differences in the latent trait.

We obtain an estimate of marginal reliability with a call to the #emph[marginal\_rxx] function specifying that it use the (#strong[mod1]) object.

#block[
#Skylighting(([#FunctionTok("marginal_rxx");#NormalTok("(mod1)");],));
#block[
#Skylighting(([#NormalTok("[1] 0.49972");],));
]
]
Our obtained value of .50 can be interpreted as follows. It suggests that 50% of the variance in observed scale scores is due to true differences in the latent trait, with the remaining 50% due to measurement error. Because it is similar to coefficient alpha, the .70 standard for acceptable reliability can be used. We see that our marginal reliabilty value falls well short of that cutoff.

== Step 6: Compute scores
<step-6-compute-scores>
There are three sets of scores that might be of use to an applied practitioner (or researcher). The most straightforward scoring procedure is to simply sum the items. As noted, the SCOFF summary scale score is a total of the five items yielding a score of 0 to 5 with higher scores corresponding to higher levels of eating disorder risk. Although the sum score approach is viable, scale users should be aware that using this approach assumes that items are equally weighted, that is, each item equally contributes to the total score. We know this assumption is not strictly met as evidenced by the variability in IRT parameter estimates (especially the a-parameter variability).

As an alternative, we can use our model parameters to generate estimates of respondent theta scores. These scores are referred to as person parameters in IRT (they are called factor scores in CFA). We use a latent trait scoring procedure called #emph[expected a posteriori] (EAP) estimation to generate the scores. Keep in mind the estimates are in the theta (standard normal) metric so they are z-like scores.

The commands shown below estimate the EAP scores and create some additional helpful output:

- In the first line, we create and object called #strong[eapscores] using the #emph[fscores] function and and define it as a dataframe
- In the fscores function we specify the object as mod1 (#strong[object = mod1]), define the method as EAP (#strong[method = "EAP"]), and use the #strong[full.scores = FALSE] argument to display response patterns (more on this below).

#block[
#Skylighting(([#NormalTok("eapscores ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.data.frame");#NormalTok("(");#FunctionTok("fscores");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1, ");],
[#NormalTok("                                   ");#AttributeTok("method =");#NormalTok(" ");#StringTok("'EAP'");#NormalTok(", ");],
[#NormalTok("                                   ");#AttributeTok("full.scores =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok("))");],));
]
As a default, a third type of reliability---empirical reliability---is computed. It provides an estimate of reliability based on the specific sample data and the estimated parameters for the sample. The range of empirical reliability values is 0 to 1 with higher values corresponding to better reliability.

Our obtained value of .55 suggests that roughly 55% of the observed variance in our scale scores is due to the respondent's true score (the actual level of the trait being measured) and 45% of observed score variance is due to measurement error. Values below .70 suggest that the scale has limited or poor reliability. As with the marginal reliability estimate, we see that our empirical reliability value falls well short of that cutoff.

A table of theta score estimates is shown below. A fundamental feature highlighted in this table is that IRT uses response patterns as the basis for its estimation process. For example, there are 32 unique responses in our data set (there are 2 responses available for the 5 items so the number of unique patterns = $2^5$). (Note: Each of our 3356 respondents has one of the response patterns). The F1 column presents the estimated theta score each response pattern. For example, respondents who did not endorse any item (Pattern 1) had an estimated theta score of -.53. Respondents who (questionably) endorsed all five items (Pattern 32) had an estimated score of 2.15.

Some highlights about F1 score are:

- Higher values on F1 generally indicate a higher level of the latent trait. On our SCS scale a higher theta score corresponds to a higher eating disorder risk.
- The scores are standardized (they are z-scores) with a mean = 0 and a standard deviation = 1. Negative scores are below the mean while positive scores are the mean.
- The scores have all the characteristics of normal distributions which can be quite useful in statistical testing.

#block[
#Skylighting(([#NormalTok("eapscores");],));
#block[
#Skylighting(([#NormalTok("   Item.1 Item.2 Item.3 Item.4 Item.5        F1   SE_F1");],
[#NormalTok("1       0      0      0      0      0 -0.534813 0.76169");],
[#NormalTok("2       0      0      0      0      1  0.300521 0.56211");],
[#NormalTok("3       0      0      0      1      0  0.271884 0.56888");],
[#NormalTok("4       0      0      0      1      1  0.782043 0.47071");],
[#NormalTok("5       0      0      1      0      0 -0.037444 0.64518");],
[#NormalTok("6       0      0      1      0      1  0.583512 0.50190");],
[#NormalTok("7       0      0      1      1      0  0.560762 0.50615");],
[#NormalTok("8       0      0      1      1      1  0.994687 0.45069");],
[#NormalTok("9       0      1      0      0      0  0.600077 0.49889");],
[#NormalTok("10      0      1      0      0      1  1.026192 0.44898");],
[#NormalTok("11      0      1      0      1      0  1.008102 0.44992");],
[#NormalTok("12      0      1      0      1      1  1.395796 0.45130");],
[#NormalTok("13      0      1      1      0      0  0.832393 0.46466");],
[#NormalTok("14      0      1      1      0      1  1.226743 0.44534");],
[#NormalTok("15      0      1      1      1      0  1.208989 0.44517");],
[#NormalTok("16      0      1      1      1      1  1.608180 0.46875");],
[#NormalTok("17      1      0      0      0      0  0.363816 0.54747");],
[#NormalTok("18      1      0      0      0      1  0.846380 0.46312");],
[#NormalTok("19      1      0      0      1      0  0.827084 0.46526");],
[#NormalTok("20      1      0      0      1      1  1.221873 0.44528");],
[#NormalTok("21      1      0      1      0      0  0.634388 0.49287");],
[#NormalTok("22      1      0      1      0      1  1.054242 0.44771");],
[#NormalTok("23      1      0      1      1      0  1.036260 0.44849");],
[#NormalTok("24      1      0      1      1      1  1.424327 0.45304");],
[#NormalTok("25      1      1      0      0      0  1.067488 0.44721");],
[#NormalTok("26      1      1      0      0      1  1.456438 0.45523");],
[#NormalTok("27      1      1      0      1      0  1.437932 0.45394");],
[#NormalTok("28      1      1      0      1      1  1.875841 0.50358");],
[#NormalTok("29      1      1      1      0      0  1.267600 0.44606");],
[#NormalTok("30      1      1      1      0      1  1.674060 0.47613");],
[#NormalTok("31      1      1      1      1      0  1.653859 0.47377");],
[#NormalTok("32      1      1      1      1      1  2.154673 0.55111");],));
]
]
The SE\_F1 column presents the standard error (SE) for each estimate. There are three ways to think about standard errors:

- As a measure of precision: The SE represents the uncertainty or precision associated with each individual's EAP score. A smaller SE indicates a more precise estimate of the latent trait (e.g., eating disorder risk).
- Confidence intervals (CIs): You can use the SE to construct confidence intervals around the EAP scores. For example, a 95% confidence interval for an individual's EAP score would be approximately EAP score ± 1.96 \* SE. This interval indicates the range within which the individual's true score is likely to lie with a 95% probability. The #emph[mirt] program does not provide CIs for estimates but they are easy to compute.
- Relationship to reliability: The SE is directly related to the reliability of the test or scale used to generate the scores. A lower SE suggests higher reliability, meaning the test is providing more consistent and accurate estimates of the latent trait.

In summary, IRT model-based theta scores have favorable properties that improve on a summed score approach. First, model-based scores reflect the impacts of parameter estimates obtained from the IRT model used. As a result, because they are weighted by item parameters, theta score estimates often show more variability than summed scores. As we noted above, they also can be interpreted in the standard normal framework; because they are given in a standard normal metric, we can use our knowledge of the standard normal distribution to make score comparisons across individuals. Lastly, theta can be used in statistical procedures and model testing.

In the next step, we combine estimated theta scores with sum scores. Details about the code used for the next output are as follows:

- We compute a #strong[scaleSum] object which is an item sum (total) score
- The #emph[cbind] function combines the #strong[eapscores] and #strong[scaleSum] objects by columns into a #strong[df] object (arbitrary name - we just made it up - call it what you like)
- Next, we sort the #strong[df] object using the #emph[order] function creating a #strong[df\_sorted] object by lo to high scaleSum values
- Finally, we display the #strong[df\_sorted] dataframe contents

#block[
#Skylighting(([#NormalTok("scaleSum  ");#OtherTok("<-");#NormalTok(" eapscores");#SpecialCharTok("$");#NormalTok("Item");#FloatTok(".1");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" eapscores");#SpecialCharTok("$");#NormalTok("Item");#FloatTok(".2");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" eapscores");#SpecialCharTok("$");#NormalTok("Item");#FloatTok(".3");#NormalTok(" ");#SpecialCharTok("+");],
[#NormalTok("             eapscores");#SpecialCharTok("$");#NormalTok("Item");#FloatTok(".4");#NormalTok(" ");#SpecialCharTok("+");#NormalTok(" eapscores");#SpecialCharTok("$");#NormalTok("Item");#FloatTok(".5");],
[#NormalTok("df        ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cbind");#NormalTok("(eapscores, scaleSum)");],
[#NormalTok("df_sorted ");#OtherTok("<-");#NormalTok(" df[");#FunctionTok("order");#NormalTok("(");#SpecialCharTok("+");#NormalTok("df");#SpecialCharTok("$");#NormalTok("scaleSum), ]");],
[#NormalTok("df_sorted");],));
#block[
#Skylighting(([#NormalTok("   Item.1 Item.2 Item.3 Item.4 Item.5        F1   SE_F1 scaleSum");],
[#NormalTok("1       0      0      0      0      0 -0.534813 0.76169        0");],
[#NormalTok("2       0      0      0      0      1  0.300521 0.56211        1");],
[#NormalTok("3       0      0      0      1      0  0.271884 0.56888        1");],
[#NormalTok("5       0      0      1      0      0 -0.037444 0.64518        1");],
[#NormalTok("9       0      1      0      0      0  0.600077 0.49889        1");],
[#NormalTok("17      1      0      0      0      0  0.363816 0.54747        1");],
[#NormalTok("4       0      0      0      1      1  0.782043 0.47071        2");],
[#NormalTok("6       0      0      1      0      1  0.583512 0.50190        2");],
[#NormalTok("7       0      0      1      1      0  0.560762 0.50615        2");],
[#NormalTok("10      0      1      0      0      1  1.026192 0.44898        2");],
[#NormalTok("11      0      1      0      1      0  1.008102 0.44992        2");],
[#NormalTok("13      0      1      1      0      0  0.832393 0.46466        2");],
[#NormalTok("18      1      0      0      0      1  0.846380 0.46312        2");],
[#NormalTok("19      1      0      0      1      0  0.827084 0.46526        2");],
[#NormalTok("21      1      0      1      0      0  0.634388 0.49287        2");],
[#NormalTok("25      1      1      0      0      0  1.067488 0.44721        2");],
[#NormalTok("8       0      0      1      1      1  0.994687 0.45069        3");],
[#NormalTok("12      0      1      0      1      1  1.395796 0.45130        3");],
[#NormalTok("14      0      1      1      0      1  1.226743 0.44534        3");],
[#NormalTok("15      0      1      1      1      0  1.208989 0.44517        3");],
[#NormalTok("20      1      0      0      1      1  1.221873 0.44528        3");],
[#NormalTok("22      1      0      1      0      1  1.054242 0.44771        3");],
[#NormalTok("23      1      0      1      1      0  1.036260 0.44849        3");],
[#NormalTok("26      1      1      0      0      1  1.456438 0.45523        3");],
[#NormalTok("27      1      1      0      1      0  1.437932 0.45394        3");],
[#NormalTok("29      1      1      1      0      0  1.267600 0.44606        3");],
[#NormalTok("16      0      1      1      1      1  1.608180 0.46875        4");],
[#NormalTok("24      1      0      1      1      1  1.424327 0.45304        4");],
[#NormalTok("28      1      1      0      1      1  1.875841 0.50358        4");],
[#NormalTok("30      1      1      1      0      1  1.674060 0.47613        4");],
[#NormalTok("31      1      1      1      1      0  1.653859 0.47377        4");],
[#NormalTok("32      1      1      1      1      1  2.154673 0.55111        5");],));
]
]
The importance of this table is is that it illustrates how IRT model-based scores have favorable properties that improve on a summed score approach. The file is sorted by the sum scores. What we in this sorting is that sum scores are obtained by different configurations of responses. We see, for example, in pattern 25 the sum score is generated by endorsements to Item 1 and Item 2. The sum score for pattern 11 is also a 2 but it is generated by endorsements to Item 2 and Item 4. So we have the same score for those patterns based on different items. In this scoring schema, there is an implicit assumption that items are equally weighted which, again, we know is not true.

Model-based estimated theta scores reflect the impacts of item parameter estimates and therefore differential weighting. As a result, because they are weighted by item parameters, theta score estimates show more variability than summed scores. For example, for our summed score of 2, we see that theta estimates range from a low value of .56 (pattern 7) to a high of 1.07 (pattern 25). A quick glance at this tables illustrates the increased variability of theta was can be quite helpful in looking at statistical relationship.

Finally, once model-based theta score estimates are computed, it often is of interest to transform those estimates into the original scale metric. A scale characteristic function provides a means of transforming estimated theta scores to expected true scores in the original scale metric. This transformation back into the original scale metric provides a more familiar frame of reference for interpreting scores. In this study, expected true scores refer to scores on the scale metric (0 to 5) that are expected as a function of estimated theta scores.

The following lists some important elements of true score estimation:

- Theta Scores: As we discussed above, an EAP theta score represents a respondent's estimated trait level on the SCS scale. Because it is expressed in standard normal units,is has no inherent unit of measurement besides its position relative to other theta scores.
- True Scores: True scores, in this context, represent the expected score a respondent would obtain on the SCS if there were no measurement error. In IRT, true scores are expressed on the original scale metric. In our case, the total score range is 0 - 5.
- Scale Characteristic Curve (SCC): The SCC is a graphical representation of the relationship between theta scores and their corresponding expected true scores on the measurement scale (in our case the SCS). It essentially shows how the probability of the the SCS overall expected score changes as the estimated theta score changes. Transformation:
- By using the SCC, you can plug in a theta score and find the corresponding expected true score on the original scale. This allows you to translate the abstract theta score into a more familiar and interpretable score within the original measurement context.

The scale characteristic function can be graphically displayed as shown below. It has a straightforward use; for any given estimated theta score we can easily find a corresponding expected true score in the summed scale score metric. We illustrate that in the following plot we created using another R graphics package called ggplot2.

#align(center)[#box(image("IRT1_files/figure-typst/unnamed-chunk-25-1.svg"))]
In this example, an estimated theta score of just over +1 would translate into an expected true score of 2 which is the clinical cutoff for the scale. These true score transformations often are of interest in practical situations where scale users are not familiar with theta scores. Also, true score estimates can be used in other important statistical analyses and are often improvements over traditional summed scores.

== Summary
<summary-1>
What follows is a brief summary of our conclusions.

- The basic descriptive summary of each item illustrated the 'relatively rare' nature of eating disorder symptoms. Item means ranged from .10 for Item 1 to .22 for Item 2. Various item-total correlations indicated that items had positive correlations with the summed score scale. Item 2 had the highest item-total correlation (both item-included and item-excluded); Item 3 had the lowest correlation. The overall Cronbach's alpha for all items was .67. \
- Our unidimensionality and local independence analysis indicated the SCOFF items met the assumptions of IRT model-building by measuring a latent construct in common. This latent construct was eating disorder risk. For all of the analyses we conducted, eating disorder risk was represented as theta.
- There was substantial variability in how items measured eating disorder risk. Location and slope parameters provided important insights into this variability with location parameters indicating how much eating disorder risk it took to endorse an item and item slope parameters indicating how well an item discriminated risk. Item 2 (Do you worry you have lost control over how much you eat?) was the most discriminating item; Item 3 (Have you recently lost more than fourteen pounds) was the least discriminating item.
- Model-based estimates of eating disorder risk were concentrated in the 0 ≤ theta ≤ +3 range with the most reliable (precise) estimates falling in the +.5 ≤ theta ≤ +2.5 range. The estimated scores clustered around theta = +1 which is the theta value that corresponds to an expected true score close to the clinical cutoff value of two. It is not uncommon for clinical and screening scale with low item endorsements to measure a narrow band of a construct and to concentrate around a clinical threshold value.
- Scale reliability was poor by any standard. We computed three reliability coefficient with the following values (coefficient alpha = .67, marginal reliability = . 50, and empirical reliability = .55) none of which exceeded a .70 cutoff for acceptable scale reliability. It's worth noting the the SCOFF scale reliability in the literature is consistently substandard.
- A final important take-away from this study is that results do not support the generally recommended scoring rule of using a summed score of two or greater to flag a respondent as being at eating disorder risk. The SCOFF items are not equally weighted as is clearly indicated by slope parameters and standardized factor loadings.The items ranked in order of discriminating ability are:
  + Do you worry you have lost control over how much you eat?
  + Do you make yourself sick because you feel uncomfortably full?
  + Would you say that food dominates your life?
  + Do you believe yourself to be fat when others say you are too thin?
  + Have you recently lost more than fourteen pounds in a three-month period?
- In an ideal situation, we advocate using an IRT-based scoring approach where the weights of the items (item parameters) are incorporated into the predictions of theta scores and those scores are then used to estimate expected true scores.

== References
<references-5>
= Item Response Theory - Polytomous Responses
<item-response-theory---polytomous-responses>
== Introduction
<introduction-7>
Many of the scales used in applied research and practice are composed of items that use polytomous response scales. For example, Likert-type items where a respondent is asked to rate the level of agreement or disagreement with an item are popular and qualify as polytomous in nature. This vignette is designed to illustrate how item response theory (IRT) methods can be used to do a detailed analysis of polytomous items. Although there are multiple IRT modelling frameworks useful for polytomous responses @hambleton_2010, we will use the graded response model (GRM) framework in our example analysis. The GRM is useful in applied measurement research @paek_cole_2020, and is a suitable model for scales measuring constructs like attitudes, opinions, satisfaction, or severity of symptoms, all of which are commonly used in applied assessments.

== The Scale
<the-scale-1>
The Adolescent Health School Connectedness Scale (SCS) is designed to be used in school needs assessments and program evaluations @furlong_2011. The data used in this study came from 3,994 seventh grade students in seventeen school districts in a large mid-western urban county. The data were collected as a part of a coordinated, county-wide effort to identify academic, social, and emotional needs of seventh grade students.

The SCS scale items are:

+ I feel close to people at my school
+ I am happy to be at my school
+ I feel like I am a part of my school
+ I feel safe at my school

The Likert-type response categories are #emph[Strongly disagree] (1), #emph[Disagree] (2), #emph[Can't decide] (3), #emph[Agree] (4), and #emph[Strongly agree] (5). The scoring rule for the scale is straightforward --- it is a the sum of item responses and has a range of 4 to 20. Higher scores correspond to higher school connectedness.

== The Analysis
<the-analysis-1>
We follow a structured approach to our analysis composed of the following recommended steps:

+ Assess data
+ Assess IRT assumptions
+ Assess model, item, and person fit
+ Examine parameter estimates
+ Examine and interpret plots
+ Compute and interpret scores
+ Draw conclusions

== Preliminaries: Load Packages and Data File
<preliminaries-load-packages-and-data-file-1>
We use the #emph[mirt] package @chalmers_2012, the #emph[psych] package @revelle_2025, and the #emph[mokken] @mokken_2012 package for the analysis. We use the #emph[library] function to load them for this analysis session.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(mirt)");],
[#FunctionTok("library");#NormalTok("(psych)");],
[#FunctionTok("library");#NormalTok("(mokken)");],));
]
Our data file is in a comma separated values (.csv) format and is loaded with the #strong[read.csv] function. The #strong[file = "connect.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that data values are separated by a comma (we know this already since it is a .csv file).

The SCS items are in the first four columns so we need to select those columns with the #strong[data\[c(1:4)\]] code and assign them to an object called #strong[SCS]. The #strong[\<-] is called the assignment operator in R and is used to create new objects. We refer to the #strong[SCS] object in various steps that follow.

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"connect.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep =");#NormalTok(" ");#StringTok("\",\"");#NormalTok(")");],
[#NormalTok("SCS ");#OtherTok("<-");#NormalTok("(data[,");#DecValTok("1");#SpecialCharTok(":");#DecValTok("4");#NormalTok("])");],));
]
== Step 1: Assess Data
<step-1-assess-data-1>
Once the data file is loaded, we use the R #emph[apply] function to do a quick look at response frequencies. This examination will tell us if we have sufficient numbers of responses in each category to continue with the analysis. The arguments for this are as follows: #strong[X = SCS] designates the data file, #strong[MARGIN = 2] indicates we want a column summary, and #strong[FUN = table] indicates we want results to be displayed in a table.

#block[
#Skylighting(([#FunctionTok("apply");#NormalTok("(");#AttributeTok("X =");#NormalTok(" SCS, ");],
[#NormalTok("      ");#AttributeTok("MARGIN =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("      ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  sc.1 sc.2 sc.3 sc.4");],
[#NormalTok("1  118  231  189  183");],
[#NormalTok("2  247  333  368  294");],
[#NormalTok("3  660  697  730  641");],
[#NormalTok("4 2075 1782 1852 1657");],
[#NormalTok("5  894  951  855 1219");],));
]
]
These frequencies indicate that students tended to endorse categories 4 and 5 (the #emph[Agree] and #emph[Strongly agree] categories). To provide a little more detailed look the items, the #emph[itemstats] function in #emph[mirt] has some helpful data summary methods that we illustrate below. We stress here that you will have examined your data carefully before you start the IRT analysis - checking for missing vales, recoding variables, looking at distributions, etc. We are providing this material because it is a part of the #emph[mirt] package and because it produces nice, quickly examined data summaries that are specifically oriented towards measurement.

First, let's examine response proportions. We know from our #emph[apply] frequency analysis that the #emph[Agree] or #emph[Strongly agree] response categories had the highest number of responses. Since these are counts, we also are interested in what proportion (or percentage) of respondents endorsed a particular category. The #emph[itemstats] function in #emph[mirt] does this as shown below. First, we create an #strong[istats] object from the #strong[itemstats(SCS)] function call. The #strong[istats] object has three sections each of which we can select by the #strong[istats\$] code. For example, to view the response proportion section we use the #strong[istats\$proportions] call.

#block[
#Skylighting(([#NormalTok("istats ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("itemstats");#NormalTok("(SCS)");],
[#NormalTok("istats");#SpecialCharTok("$");#NormalTok("proportions");],));
#block[
#Skylighting(([#NormalTok("         1     2     3     4     5");],
[#NormalTok("sc.1 0.030 0.062 0.165 0.520 0.224");],
[#NormalTok("sc.2 0.058 0.083 0.175 0.446 0.238");],
[#NormalTok("sc.3 0.047 0.092 0.183 0.464 0.214");],
[#NormalTok("sc.4 0.046 0.074 0.160 0.415 0.305");],));
]
]
We see in the above proportions that over 40% of the students selected the #emph[Agree] and well over 60% of the students selected either the #emph[Agree] or #emph[Strongly agree] categories.

The next statement - #strong[istats\$itemstats] - generates a table displaying various summaries.

#block[
#Skylighting(([#NormalTok("istats");#SpecialCharTok("$");#NormalTok("itemstats");],));
#block[
#Skylighting(([#NormalTok("        N K  mean    sd total.r total.r_if_rm alpha_if_rm");],
[#NormalTok("sc.1 3994 5 3.846 0.938   0.689         0.477       0.745");],
[#NormalTok("sc.2 3994 5 3.723 1.091   0.792         0.592       0.685");],
[#NormalTok("sc.3 3994 5 3.705 1.051   0.813         0.637       0.659");],
[#NormalTok("sc.4 3994 5 3.860 1.074   0.753         0.533       0.718");],));
]
]
The mean for each item reflects the fact that responses were concentrated in the positive end of the scale, e.g., each of the means located just below 4. Standard deviations were similar. The #strong[total.r] displays item-scale correlations with the items included. These correlations were high indicating strong inter-item relationships. The #strong[total.r\_if\_rm] column is displays item-scale correlations with the item removed. These correlations also are high. Finally, the #strong[alpha\_if\_rm] column displays the change in alpha if an item is dropped. For example, for sc.3 the drop from .76 to .66 was substantial; there was also a large drop for sc.2 from .76 to .69. If dropping an item causes a decrease in coefficient alpha, it means the removed item was likely contributing to the overall reliability of the test. This suggests the dropped item is measuring the same construct, helps to strengthen the overall measurement of the intended construct, and important for overall reliability, its removal leads to a less reliable measure. According to this analysis, sc.2 and sc.3 are important to the reliability of the school connectedness construct.

Finally, the #strong[istats\$overall] statement produces summary statistics for the overall score (sum score).

#block[
#Skylighting(([#NormalTok("istats");#SpecialCharTok("$");#NormalTok("overall");],));
#block[
#Skylighting(([#NormalTok("    N mean_total.score sd_total.score ave.r  sd.r alpha SEM.alpha");],
[#NormalTok(" 3994           15.135          3.172 0.441 0.076  0.76     1.554");],));
]
]
The the mean of the sum scale is 15.16 and the standard deviation is 3.17. Coefficient alpha acceptable with a value of .76 and the scale standard error is 1.55.

== Step 2: Assess IRT Assumptions
<step-2-assess-irt-assumptions-1>
In the prior chapter describing how to use IRT methods for dichotomous response, we discussed the need to examine assumtions prior to moving forward with an analysis. The same assumptions apply when analyzing polytomous responses.

=== Monotonicity
<monotonicity-1>
Again, we use the #strong[check.monotonicity] function in the #strong[mokken] package to assess this assumption. We create a #strong[mono] object and print it with the #strong[summary] function. We are primarily interested in the \#vi column which lists the number of monotonicity violations found. We see in the table that item violations were all zero.

#block[
#Skylighting(([#NormalTok("mono ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("check.monotonicity");#NormalTok("(SCS)");],
[#FunctionTok("summary");#NormalTok("(mono)");],));
#block[
#Skylighting(([#NormalTok("     ItemH #ac #vi #vi/#ac maxvi sum sum/#ac zmax #zsig crit");],
[#NormalTok("sc.1  0.41  60   0       0     0   0       0    0     0    0");],
[#NormalTok("sc.2  0.48  60   0       0     0   0       0    0     0    0");],
[#NormalTok("sc.3  0.51  60   0       0     0   0       0    0     0    0");],
[#NormalTok("sc.4  0.45  60   0       0     0   0       0    0     0    0");],));
]
]
Next, we use rest-score graphs to present a visualization helpful in the evaluation the monotonicity assumption. We do a graph for each item.

To generate the graphs, we use the #strong[plot] function in the #emph[mokken] package with the following arguments:

- #strong[x = mono] is the object we created using the #strong[check.monotonicity] function above
- #strong[curves = "IRF"] indicates that we want an item response function
- #strong[items = ] indicates which item is to be used in that plot
- #strong[plot.ci = TRUE] indicates we want confidence envelops
- #strong[ask = FALSE] turns off the interactive features of the plot function

#block[
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("3");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mono, ");#AttributeTok("curves =");#NormalTok(" ");#StringTok("\"IRF\"");#NormalTok(", ");#AttributeTok("items =");#NormalTok(" ");#DecValTok("4");#NormalTok(", ");#AttributeTok("plot.ci =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("ask =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
]
#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#box(image("IRT2_files/figure-typst/unnamed-chunk-8-1.svg", width: 100.0%))

],
  rect(stroke: none, width: 100%)[
#box(image("IRT2_files/figure-typst/unnamed-chunk-8-2.svg", width: 100.0%))

],
)
#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#box(image("IRT2_files/figure-typst/unnamed-chunk-8-3.svg", width: 100.0%))

],
  rect(stroke: none, width: 100%)[
#box(image("IRT2_files/figure-typst/unnamed-chunk-8-4.svg", width: 100.0%))

],
)
We see in the above graphs that the line steadily increases over rest score grouping. This is exactly what we want to see --- that there is a positive increasing relationship between the item response function and the rest score groups. We conclude that the monotonicity assumption for our scale items in met.

=== Unidimensionality
<unidimensionality-1>
We use the #emph[unidim] function in the #emph[psych] package to assess unidimensionality. The #strong[key = SCS] argument tells #emph[unidim] to use the four SCS items and the #strong[cor = "poly"] argument tells #emph[unidim] to use polychoric correlations which are appropriate for polytomous items.

#block[
#Skylighting(([#FunctionTok("unidim");#NormalTok("(");#AttributeTok("key =");#NormalTok(" SCS, ");],
[#NormalTok("       ");#AttributeTok("cor =");#NormalTok(" ");#StringTok("\"poly\"");#NormalTok(")");],));
#block[
#Skylighting(([],
[#NormalTok("A measure of unidimensionality ");],
[#NormalTok(" Call: unidim(keys = SCS, cor = \"poly\")");],
[],
[#NormalTok("Unidimensionality index = ");],
[#NormalTok("       u      tau    rho_c    alpha     av.r median.r      CFI      ECV ");],
[#NormalTok("    0.98     0.98     1.00     0.80     0.50     0.52     0.99     0.95 ");],
[#NormalTok("   F1/F2      MAP ");],
[#NormalTok("    3.87     0.11 ");],
[],
[#NormalTok("unidim adjusted index reverses negatively scored items.");],
[#NormalTok("alpha    Based upon reverse scoring some items.");],
[#NormalTok("average and median  correlations are based upon reversed scored items");],));
]
]
In this output, we are primarily interested in the 'u' index. This index has a range of 0 -- 1.0 with a higher value corresponding to an increased confidence that the scale is unidimensional. Given our obtained value of u = .98, we confidently conclude our items are unidimensional.

=== Local Independence
<local-independence-1>
Finally, although there several indices available for assessing local independence, we will focus on standardized residual correlations.

The commands to do this analysis are shown below (these are also the commands we used for our dichotomous data). First, We create an R object - #strong[mod1] - as a function of the #emph[mirt] call. In that call we ask #emph[mirt] to use the SCS items (#strong[data = SCS]) to compute a one factor (#strong[model = 1]) GRM (#strong[itemtype = "graded"]) with standard errors (#strong[SE = TRUE]). The #strong[verbose = FALSE] arguments means we do not want the estimation cycles shown in the output. The second command calls the #emph[residuals] function and asks it to use the mod1 object (#strong[obj = mod1]). Standardized residual correlations are produced as a default when no addional arguments are included.

#block[
#Skylighting(([#NormalTok("mod1 ");#OtherTok("<-");#NormalTok(" (");#FunctionTok("mirt");#NormalTok("(");#AttributeTok("data =");#NormalTok(" SCS, ");],
[#NormalTok("              ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("itemtype =");#NormalTok(" ");#StringTok("'graded'");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok("))");],
[#FunctionTok("residuals");#NormalTok("(mod1)");],));
#block[
#Skylighting(([#NormalTok("LD matrix (lower triangle) and standardized residual correlations (upper triangle)");],
[],
[#NormalTok("Upper triangle summary:");],
[#NormalTok("   Min. 1st Qu.  Median    Mean 3rd Qu.    Max. ");],
[#NormalTok(" -0.096  -0.083  -0.080  -0.028   0.041   0.089 ");],
[],
[#NormalTok("        sc.1    sc.2    sc.3   sc.4");],
[#NormalTok("sc.1          -0.084   0.082 -0.080");],
[#NormalTok("sc.2 111.562          -0.080  0.089");],
[#NormalTok("sc.3 106.994 101.054         -0.096");],
[#NormalTok("sc.4 101.474 126.103 145.778       ");],));
]
]
In this output we are primarily interested in the standardized residual correlations shown in the upper triangle (above the diagonal). Summary measures for the 6 pairwise residual correlations are as follows: min = -.096, max = .089, and Mean = -.028. Measurement researchers suggest that a residual correlation greater than .20 should be flagged as possible violation of local dependence @demars_2010. Using that rule, we determined there was no evidence of violations of local independence.

== Step 3: Assess Model, Item, and Person Fit
<step-3-assess-model-item-and-person-fit-1>
Once we determine that our model assumptions have been met, we can then examine model, item, and person fit.

=== Model Fit
<model-fit-1>
We assess model fit using four recommended measures: C2, C2-RMSEA, standardized root mean square residual (SRMR), and comparative fit index (CFI).

- C2 is a limited information fit index developed specifically for polytomous response data @cai_monroe_2014. It is a chi-square type measure and is, therefore, susceptible to sample size in its interpretation. The main problem with interpreting C2 when using large samples is that the test can be overly sensitive, leading to statistically significant results even when the observed differences are not practically significant.
- A better measure is to use the C2-based root mean square error of approximation (C2-RMSEA) fit index. Unlike the C2 index, C2-RMSEA is not effected by sample size and, importantly, is considered an effect size with confidence intervals. #cite(<maydeu_joe_2014>, form: "prose") recommend the following C2-RMSEA cutoffs: \<= .08 for adequate fit and \<= .05 for close fit.
- The standardized root mean square residual is a measure of model fit that assess the average difference between the observed and expected (model implied) correlations in a dataset. It essentially quantifies the discrepancy between the data and the model predictions, with lower values indicating a better fit. #cite(<maydeu_joe_2014>, form: "prose") recommend the following SRMR cutoffs: \<= .05 for adequate fit and \<= .027 for close fit.
- The Comparative Fit Index (CFI) is a goodness-of-fit index that assesses how well a proposed model fits the data, compared to a baseline model (an independence or null model). It ranges from 0 to 1, with higher values indicating a better fit. Values \>= .95 are considered indicative of good fit @hu_bentler_1999.

The commands to assess model fit are shown below. We call the #emph[M2] function, ask it to use the mod1 object (#strong[obj = mod1]) to compute the C2 index (#strong[type = "C2"]) and related indexes.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("5");#NormalTok(")");],
[#FunctionTok("M2");#NormalTok("(");#AttributeTok("obj =");#NormalTok(" mod1, ");],
[#NormalTok("   ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"C2\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("          M2 df p RMSEA RMSEA_5 RMSEA_95 SRMSR   TLI   CFI");],
[#NormalTok("stats 28.201  2 0 0.057    0.04    0.077 0.022 0.983 0.994");],));
]
]
The obtained values for C2-RMSEA = .057 (95% CI\[.040, .077\]), SRMSR = .022, and CFI = .995 suggest that the model fits the data reasonably well using suggested cutoff values listed above.

=== Item Fit
<item-fit-1>
Our second area of fit interest is to assess how well each item fits the model. Poorly fitting items in IRT models can lead to inaccurate theta score estimates, misclassifications if a scale is used to classify respondents, and compromised scale validity.

For this assessment, we use a recommended index -- the generalized #emph[S-X2] index. This index is specifically designed to be used with polytomous items assessed by a GRM model @kang_chen_2011. Since #emph[S-X2] is a chi-square, it suffers from the same problem discussed above with the C2 index. When using large samples, #emph[S-X2] is overly sensitive, meaning that it will find item misfit (a significant p-value) more as a function of sample size than actual misfit. What we are looking for in an item fit index is a p-value \>= to .05 (in effect, we want to see non-significant p-values).

To aid in the interpretation of item misfit, #emph[mirt] computes an #emph[RMSEA] value which can be used to assess degree of item fit. We can use the cutoffs listed above where values \<= .08 are considered evidence of acceptable item fit.

The call for itemfit is #strong[itemfit(mod1)].

#block[
#Skylighting(([#FunctionTok("itemfit");#NormalTok("(mod1)");],));
#block[
#Skylighting(([#NormalTok("  item   S_X2 df.S_X2 RMSEA.S_X2 p.S_X2");],
[#NormalTok("1 sc.1 79.008      28      0.021  0.000");],
[#NormalTok("2 sc.2 35.592      26      0.010  0.099");],
[#NormalTok("3 sc.3 35.915      25      0.010  0.073");],
[#NormalTok("4 sc.4 94.716      28      0.024  0.000");],));
]
]
All of the RMSEA values are \<= .08 indicating that each item had an adequate fit with the model.

=== Person Fit
<person-fit-1>
Person fit in IRT assesses how well an individual's response pattern matches what the IRT model predicts. It can identify inconsistent behaviors like random guessing or faking by using statistics that flag unusual response sequences@felt_2017@jones_2023.

The core concepts of person fit are as follows:

- #strong[Model-Data Congruence:] Person fit checks if an individual's responses align with expected probabilities given their estimated theta
- #strong[Detects Aberrant Response Behavior:] It detects aberrant response behavior due to guessing or careless errors, faking or misinterpretation, inconsistent responding, or extreme responding (e.g., straight lining).
- #strong[Method Effects:] Finally, person fit is an excellent tool for detecting method effects in social and psychological surveys.

We assessed person fit using the following code. We used the #strong[personfit] function with the #strong[x = mod1], #strong[method = "EAP"] scoring method, and #strong[stat.only = FALSE] arguments to create the #strong[pfit] object. We sorted the output with the #strong[sorted.dat \<- pfit\[order(pfit\$Zh),\]] and listed the first 20 records with the #strong[head(sorted.dat,20)] function and the last 20 records with the #strong[tail(sorted.dat,20)] function.

#block[
#Skylighting(([#NormalTok("pfit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("personfit");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("                  ");#AttributeTok("method =");#NormalTok(" ");#StringTok("\"EAP\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("stats.only =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#NormalTok("sorted.dat ");#OtherTok("<-");#NormalTok(" pfit[");#FunctionTok("order");#NormalTok("(pfit");#SpecialCharTok("$");#NormalTok("Zh),]");],
[#FunctionTok("head");#NormalTok("(sorted.dat,");#DecValTok("20");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("     sc.1 sc.2 sc.3 sc.4 outfit z.outfit  infit z.infit      Zh");],
[#NormalTok("790     5    1    5    1 7.2364   3.1629 7.7179  3.2910 -4.9161");],
[#NormalTok("2341    1    1    5    5 8.6503   3.3470 8.6230  3.3550 -4.8730");],
[#NormalTok("344     5    1    1    5 3.5261   2.7463 3.5044  2.7265 -4.8393");],
[#NormalTok("345     5    1    1    5 3.5261   2.7463 3.5044  2.7265 -4.8393");],
[#NormalTok("1724    1    5    2    1 3.4480   2.8330 3.6235  2.9637 -4.6263");],
[#NormalTok("224     1    5    1    4 4.1681   2.9744 3.9429  2.8329 -4.4247");],
[#NormalTok("358     5    2    5    1 5.8600   2.6675 6.4252  2.8388 -4.3087");],
[#NormalTok("2365    2    5    5    2 5.3874   2.4423 5.9248  2.5749 -4.1943");],
[#NormalTok("501     5    5    1    5 9.2146   3.4553 6.8394  2.8415 -4.1334");],
[#NormalTok("3876    5    5    1    5 9.2146   3.4553 6.8394  2.8415 -4.1334");],
[#NormalTok("22      1    3    5    2 3.9491   2.5277 3.7382  2.4041 -4.1196");],
[#NormalTok("1124    5    2    5    2 4.3587   2.1475 4.4883  2.2014 -3.7806");],
[#NormalTok("3214    5    1    5    3 5.7520   2.5612 5.5883  2.5252 -3.7408");],
[#NormalTok("1       5    1    5    5 8.3659   3.3868 8.0752  3.2074 -3.7265");],
[#NormalTok("958     5    1    5    5 8.3659   3.3868 8.0752  3.2074 -3.7265");],
[#NormalTok("3658    5    1    5    5 8.3659   3.3868 8.0752  3.2074 -3.7265");],
[#NormalTok("657     3    5    1    5 4.9481   2.5899 4.2014  2.2906 -3.6705");],
[#NormalTok("3699    5    4    1    1 3.2169   2.4975 3.1793  2.4652 -3.5754");],
[#NormalTok("93      3    1    5    5 5.9297   2.5854 5.7422  2.5433 -3.5732");],
[#NormalTok("3088    1    3    1    5 2.9252   2.4140 2.9413  2.4277 -3.4755");],));
]
#Skylighting(([#FunctionTok("tail");#NormalTok("(sorted.dat,");#DecValTok("20");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("     sc.1 sc.2 sc.3 sc.4   outfit z.outfit     infit z.infit     Zh");],
[#NormalTok("3787    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3788    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3805    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3810    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3825    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3845    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3847    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3860    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3861    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3879    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3904    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3910    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3912    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3915    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3918    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3927    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3940    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3951    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3954    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],
[#NormalTok("3968    4    4    4    4 0.010314   -1.812 0.0085618 -1.8652 1.2841");],));
]
]
In this output we are interested the the zH value @drasgow_1985. This value measures how unusual a person's response pattern is compared to what is expected by the fitted model. A large absolute zH value, say beyond 3, signals atypical behavior (faking, guessing, misunderstanding), while values near zero (like 0.5, 1.5) suggest the person fits the model well, that is, indicating responding consistent with the model. Because zH is a standardized z-score it can have either a negative or positive value. In some applications (e.g., testing), a positive high value (\> 3) indicates a response pattern that is over-fitted (e.g., straight-lining) whereas a large negative values (\< 3) suggests under-fitting (e.g., random responding, or highly atypical patterns reflecting carelessness).

Using a ± 3 threshold for Zh, the sorted output above indicates we have some questionable response patterns. Our large negative Zh values flag misfitting, atypical response patterns where a respondent's answers are less consistent than those expected for their estimated theta level. With only four items it is a challenge to assess why these response patterns are atypical but one reason is that these students had a tendency to consistently select Strongly disagree and Strongly agree responses. This tendency is known as an extreme response style and is often the reason patterns are flagged as not fitting well. In a real world, high stakes survey analysis the patterns with Zh values in excess of -3 would be dropped from further analysis.

== Step 4: Examine Item Parameter Estimates
<step-4-examine-item-parameter-estimates-1>
=== IRT Parameters
<irt-parameters-1>
Now that we have determined that model assumptions have been met and that we have good model and item fit to the data, we can examine and interpret item parameters. In a GRM, two types of parameters are estimated.

- First, an a-parameter (slope or discrimination parameter) is a measure of how well an item differentiates respondents with different levels of the latent trait. Larger values are better at differentiating values of theta. An a-parameter also can be interpreted as an indicator of the strength of a relationship between and item and the latent trait, with higher larger values corresponding to stronger relationships.

- Multiple b-parameters (boundary or threshold parameters) are estimated for polytomous models. Each b-parameter is interpreted as the point on theta where a respondent has a .5 probability of responding at or above that location on an item. There are m-1 b-parameters where m refers to the number of response categories. The SCS has five possible responses so there are four location parameters for each item. The b-parameters are expressed in theta units (standard normal z-scores) so a negative sign indicates that a parameter falls below the mean (= 0) on the theta scale and a positive value indicates that a parameter falls above the mean.

To view parameters, we call the #emph[coef] function specifying the #strong[obj = mod1], \
#strong[IRTpars = TRUE], and #strong[simplify = TRUE] produces a table of parameter estimates. (Note: We create a #strong[parms] object and then use the #strong[parms\$items] to view the table).

#block[
#Skylighting(([#NormalTok("parms ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("coef");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1, ");],
[#NormalTok("              ");#AttributeTok("IRTpars =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("simplify =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[#NormalTok("parms");#SpecialCharTok("$");#NormalTok("items");],));
#block[
#Skylighting(([#NormalTok("          a      b1      b2       b3      b4");],
[#NormalTok("sc.1 1.3750 -3.1299 -2.1126 -1.00631 1.19933");],
[#NormalTok("sc.2 2.0705 -2.0704 -1.3830 -0.61638 0.90990");],
[#NormalTok("sc.3 2.6185 -2.0213 -1.2746 -0.54299 0.93433");],
[#NormalTok("sc.4 1.6328 -2.4925 -1.6728 -0.80525 0.72872");],));
]
]
The estimated parameters are shown above. The values of the a-parameters ranged from 1.38 (sc.1) to 2.62 (sc.3). All estimates are considered high or very high using these guidelines: .01 - .34 = very low; .35 - .64 = low; .65 - 1.34 = moderate; 1.35 - 1.69 = high; \> 1.70 = very high @baker_kim_2017. In this framework, a-parameters for Connect.1 and Connect.4 would be considered high, and those for Connect.2 and Connect.3 would be considered very high.

The b-parameters parameters for each of our items indicated that they provided good coverage at lower ends of theta. For example, an interpretation of the sc.1 location parameter b3 = -1.01 is that it is the point on theta where a respondent has a .5 probability of responding to response categories “Agree”, or “Strongly agree”. Similarly, the sc.3 location parameter b4 = .93 is the point on theta where a respondent has a .5 probability of responding to the “Strongly agree” response category. We will see the effects of these parameters in plots later in the vignette.

=== Standardized Factor Loadings
<standardized-factor-loadings-1>
It is also possible to use the #emph[summary] function in #emph[mirt] to extract a standardized factor loading for each item. A few comments are in order here. IRT can be considered a form of confirmatory item factor analysis @wirth_edwards_2007. In GRM models, the item a-parameter is closely related to the factor loading in a latent factor model (like ours). A factor loading can be interpreted like any standardized loading in an item factor analysis, it is a correlation between the item and the factor.

The #emph[summary] function is straightforward - we specify the #strong[object = mod1] and #strong[SE = FALSE] to suppress SE output (to get standard errors specify #strong[SE = TRUE]).

#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1,");],
[#NormalTok("        ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("        F1    h2");],
[#NormalTok("sc.1 0.628 0.395");],
[#NormalTok("sc.2 0.772 0.597");],
[#NormalTok("sc.3 0.838 0.703");],
[#NormalTok("sc.4 0.692 0.479");],
[],
[#NormalTok("SS loadings:  2.174 ");],
[#NormalTok("Proportion Var:  0.543 ");],
[],
[#NormalTok("Factor correlations: ");],
[],
[#NormalTok("   F1");],
[#NormalTok("F1  1");],));
]
]
All of our loadings exceeded a practically significant cutoff value of .50 (while .70 is often seen as desirable, .50 indicates a moderate to strong relationship between the observed variable and the underlying latent construct). The #emph[SS loadings] value of 2.17 is the sum of the squared loadings and the #emph[proportion var] value of .543 is the proportion of total variance accounted for by the latent trait. It can be interpreted as follows: Of the total variance in the observed item responses, 54.3% is explained by the latent trait.

== Step 5: Examine and Interpret Various Plots
<step-5-examine-and-interpret-various-plots-1>
A strength of IRT is the ability to visually examine item and scale characteristics using various plots. These plots display how each item and the total scale relate to the latent trait across trait values.

In this example, we explore item and latent trait relationships using:

- Threshold Plots
- Category characteristic curves
- Item information curves
- Scale information and conditional standard error curves
- Conditional reliability curve
- Scale characteristic curve

=== Category characteristic curves
<category-characteristic-curves>
It often is of interest to examine the probabilities of responding to specific categories in an item's response scale. These probabilities are graphically displayed in the category characteristic curves (CCCs) shown below.

The commands shown below create the CCC plots. The plot function for these plots use the following arguments:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'trace'] indicates it should plot CRCs
- #strong[facet\_items = FALSE] means to not overlay ICCs on one plot
- #strong[main = "Category Characteristic Curves"] is the plot title
- #strong[auto.key = list(columns = 1, space = 'top')] are for the legend
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'trace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Category Response Curves\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("auto.key=");#FunctionTok("list");#NormalTok("(");#AttributeTok("columns =");#NormalTok(" ");#DecValTok("5");#NormalTok(", ");#AttributeTok("space =");#NormalTok(" ");#StringTok("'top'");#NormalTok("),");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT2_files/figure-typst/unnamed-chunk-16-1.svg"))]
Each symmetrical curve represents the probability of endorsing a response category (P1 = ‘Strongly disagree', P2 = ‘Disagree”, P3 = “Neither agree or disagree”, P4 = “Agree, and P5 “Strongly agree”). These curves have a functional relationship with theta; As theta increases, the probability of endorsing a category increases then response probabilities transition to the next higher category. The curve intersections (transition points) correspond to b-parameter locations. Also, the impact of category response frequencies can be noted - the curve for the #emph["Agree"] category (P4) is much larger than the other categories. The CCCs indicate that the response categories are located in the lower range of theta. This can be interpreted as follows: For most items it does not take a high level of school connectedness to endorse a response category.

=== Item information curves
<item-information-curves-1>
Information is a statistical concept that refers to the ability of an item to accurately estimate scores on theta. Item level information clarifies how well each item contributes to score estimation precision with higher levels of information leading to more accurate score estimates.

The commands shown below create the IIC plots:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'infotrace'] indicates it should plot item information curves
- #strong[facet\_items = TRUE] means to display ICCs on separate plots
- #strong[main = "Item Information Curves"] is the plot title
- #strong[as.table = TRUE] puts items in order in the table
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infotrace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Item Information Curves\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT2_files/figure-typst/unnamed-chunk-17-1.svg"))]
In polytomous models, the amount of information an item contributes depends on its slope parameter-----the larger the parameter, the more information the item provides. Further, the farther apart the location parameters (b1, b2, b3, b4), the more information the item provides. Typically, an optimally informative polytomous item will have a large a-parameter and broad category coverage (as indicated by b-parameters parameters) over theta.

Information functions are best illustrated by the item information curves for each item as displayed above. These curves show that item information is not a static quantity, rather, it is conditional on levels of theta. The relationship between slopes and information is illustrated here. Connect.1 has the lowest a-parameter and is, therefore, the least informative item. On the other hand, Connect.3 has the highest slope and provides the highest amount of statistical information. Items tended to provide the most information between -2 to + 1 theta range.

The “wavy” form of the curves reflects the fact that item information is a composite of category information, that is, each category has an information function which is then combined to form the item information function. The dips in each in curve suggest that the response category #emph[Agree] is not as informative as the #emph[Strongly disagree], #emph[Disagree], #emph[Neither agree or disagree], and #emph[Strongly agree] response categories (but only by a small margin as indicated by the shallow dip).

=== Scale information and conditional standard errors
<scale-information-and-conditional-standard-errors-1>
One particularly helpful IRT capacity is that information for individual items can be summed to form a scale information function. A scale information function is a summary of how well items, overall, provide statistical information about the latent trait. Further, scale information values can be used to compute conditional standard errors which indicate how precisely scores can be estimated across different values of theta.

The commands shown below create the scale information and standard errors plots:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'infoSE'] indicates it should plot information and SEs
- #strong[main = "Information and Standard Errors"] is the plot title
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infoSE'");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Scale Information and Standard Errors\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT2_files/figure-typst/unnamed-chunk-18-1.svg"))]
The relationship between scale information and conditional standard errors is illustrated above. The solid blue line represents the scale information function. The overall scale provided the most information in the range -2 to + 1. The red line provides a visual reference about how estimate precision varies across theta with smaller values corresponding to better estimate precision. Because conditional standard errors mathematically mirror the scale information curve, estimated score precision was best in the -2 to + 1 theta range.

=== Conditional reliability
<conditional-reliability-1>
In IRT, conditional reliability refers to the reliability of a scale score at a specific level of the latent trait. Unlike classical test theory, where reliability is often treated as a single, overall index such as coefficient alpha, IRT acknowledges that measurement precision can vary across different ability levels. Essentially, it examines how consistently a test measures an individual's ability given their estimated location on the underlying trait.

The commands shown below create the conditional reliability plot:

- #strong[x = mod1] indicates plot should use the mod1 object
- #strong[type = 'rxx'] indicates it should plot conditional reliability
- #strong[main = "Information and Standard Errors"] is the plot title
- #strong[theta\_lim = c(3,3)] means that the range of plotted theta values is -3 to +3

#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'rxx'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"Conditional Reliability\"");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(", ");#DecValTok("3");#NormalTok("))");],));
#align(center)[#box(image("IRT2_files/figure-typst/unnamed-chunk-19-1.svg"))]
The concept of conditional reliability is illustrated in the above plot. You can see reliability is high (hovering around .80) at the low end of the theta scale. It stays high through about theta = 1 where it starts to decrease. Thus, scores are most reliable at the low to mid range of theta. We should note and emphasize that the conditional reliability curve is mathematically related to both scale information and conditional standard errors through simple transformations.

Although the examination of the conditional reliability of a scale is important, examining single-value reliability coefficients can provide insights into item-scale relationships. For example, we saw that coefficient alpha = .79 for the scale. Alpha is a measure of internal consistency reliability where a cutoff of .70 is frequently recommended for an acceptably reliable scale.

Two other measures of reliability are available in #emph[mirt] ---- marginal reliability and empirical reliability. In IRT, marginal reliability is a measure of the consistency or precision of a scale as a whole across the range of the latent trait. It is reported as a single coefficient with a possible value range between 0 and 1. It is interpreted as the percent of variance in observed scores due to true differences in the latent trait.

We obtain an estimate of marginal reliability with a call to the #emph[marginal\_rxx] function specifying that it use the (#strong[mod1]) object.

#block[
#Skylighting(([#FunctionTok("marginal_rxx");#NormalTok("(mod1)");],));
#block[
#Skylighting(([#NormalTok("[1] 0.78548");],));
]
]
Our obtained value of .78 can be interpreted as follows. It indicates that 78% of the variance in observed scores is due to true differences in the latent trait, with the remaining 22% due to measurement error. Because it is similar to coefficient alpha, the .70 standard for acceptable reliability can be used. We see that our marginal reliability value exceeds that cutoff.

== \#\# Step 6: Compute scores
<step-6-compute-scores-1>
In our context of schools, the purpose of the SCS is to scale individual student differences on school connectedness -- it is its intended use. There are three sets of scores available to do that scaling. First, the most straightforward scoring procedure is to simply sum the items. As noted, the SCS summary scale score is a total of the four items yielding a score of 4 to 20 with higher scores corresponding to higher levels of connectedness. Scale users should be aware that using this approach assumes that items are equally weighted, that is, each item equally contributes to the total score. We know this assumption is not strictly met as evidenced by the variability in IRT parameter estimates (especially the a-parameter variability) and factor loadings. The differences, however, are not so substantial that the sum scoring strategy should be ruled out.

As an alternative, we can use our model parameters to generate estimates of respondent theta scores. These scores are referred to as person parameters in IRT (or factor scores in CFA). To produce these scores, we use a latent trait scoring procedure called #emph[expected a posteriori] (EAP) estimation to generate the scores @brown_croudace_2015.

The commands shown below estimate the EAP scores and create some additional helpful output:

- In the first line, we create and object called #strong[eapscores] using the #emph[fscores] function and and define it as a dataframe with the #strong[as.data.frame] function
- In the fscores function we specify the object as mod1 (#strong[object = mod1]), define the method as EAP (#strong[method = "EAP"]), and use the #strong[full.scores = FALSE] argument to display response patterns.

#block[
#Skylighting(([#NormalTok("eapscores ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("as.data.frame");#NormalTok("(");#FunctionTok("fscores");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1, ");],
[#NormalTok("                     ");#AttributeTok("method =");#NormalTok(" ");#StringTok("'EAP'");#NormalTok(", ");],
[#NormalTok("                     ");#AttributeTok("full.scores =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok("))");],));
]
A third type of reliability ---- empirical reliability ---- is computed in the #emph[fscores] function. It provides an estimate of reliability based on the specific sample data and the estimated theta parameters for the sample. The range of empirical reliability values is 0 to 1 with higher values corresponding to better reliability.

Our obtained value of .78 suggests that roughly 78% of the observed variance in our scale scores is due to the respondent's true score (the actual level of the trait being measured) and 22% of observed score variance is due to measurement error. Values above .70 suggest that the scale has good reliability. As with the marginal reliability estimate, we see that our empirical reliability value is acceptable.

In the next output, we take a look at the estimated theta scores (F1) and the standard errors of those estimated scores (SE\_F1). It is important to keep in mind that estimated scores are for patterns of responses. For example, the number of possible patterns for the SCS is as follows: there are 5 possible responses for the 4 items so the number of unique patterns is $5^4$ or 625. Individual respondents who share same response patterns get the same estimated theta scores with the same standard errors.

The #emph[headTail] function the #emph[psych] package lists details of EAP score estimates using the arguments: #strong[eapscores] is the object, #strong[top = 10] and #strong[bottom = 10] designate the number of patterns in the top and bottom of the output object.

#block[
#Skylighting(([#FunctionTok("headTail");#NormalTok("(eapscores, ");#AttributeTok("top =");#NormalTok(" ");#DecValTok("10");#NormalTok(", ");#AttributeTok("bottom =");#NormalTok(" ");#DecValTok("10");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("    sc.1 sc.2 sc.3 sc.4    F1 SE_F1");],
[#NormalTok("1      1    1    1    1 -2.69  0.54");],
[#NormalTok("2      1    1    1    2 -2.36  0.48");],
[#NormalTok("3      1    1    1    3 -2.18  0.49");],
[#NormalTok("4      1    1    1    4 -2.05  0.52");],
[#NormalTok("5      1    1    1    5 -1.98  0.54");],
[#NormalTok("6      1    1    2    1  -2.1  0.46");],
[#NormalTok("7      1    1    2    2 -1.91  0.43");],
[#NormalTok("8      1    1    2    3 -1.74  0.43");],
[#NormalTok("9      1    1    2    4 -1.59  0.46");],
[#NormalTok("10     1    1    2    5  -1.5  0.49");],
[#NormalTok("...  ...  ...  ...  ...   ...   ...");],
[#NormalTok("411    5    5    3    5  0.66  0.55");],
[#NormalTok("412    5    5    4    2  0.45  0.51");],
[#NormalTok("413    5    5    4    3   0.5  0.49");],
[#NormalTok("414    5    5    4    4  0.69  0.46");],
[#NormalTok("415    5    5    4    5  1.02  0.48");],
[#NormalTok("416    5    5    5    1   1.1  0.54");],
[#NormalTok("417    5    5    5    2   1.1  0.54");],
[#NormalTok("418    5    5    5    3  1.13  0.53");],
[#NormalTok("419    5    5    5    4  1.26   0.5");],
[#NormalTok("420    5    5    5    5  1.72  0.58");],));
]
]
In the output, the F1 column presents the theta estimates. Some highlights about F1 score are:

- Higher values on F1 generally indicate a higher level of the latent trait. On our SCS scale a higher theta score corresponds to a higher positive sense of school connectedness.
- The scores are standardized (they are z-scores) with a mean =f 0 and a standard deviation = 1. Negative scores are below the mean while positive scores are the mean.
- The scores have all the characteristics of normal distributions which can be quite useful in statistical testing.

The SE\_F1 column presents the standard error (SE) for each estimate. There are three ways to think about standard errors:

- As a measure of precision: The SE represents the uncertainty or precision associated with each individual's EAP score. A smaller SE indicates a more precise estimate of the latent trait (e.g., school connectedness).
- Confidence intervals (CIs): You can use the SE to construct confidence intervals around the EAP scores. For example, a 95% confidence interval for an individual's EAP score would be approximately EAP score ± 1.96 \* SE. This interval indicates the range within which the individual's true score is likely to lie with a 95% probability. The #emph[mirt] program does not provide CIs for estimates but they are easy to compute.
- Relationship to reliability: The SE is directly related to the reliability of the test or scale used to generate the scores. A lower SE suggests higher reliability, meaning the test is providing more consistent and accurate estimates of the latent trait.

In summary, IRT model-based theta scores have favorable properties that improve on a summed score approach. First, model-based scores reflect the impacts of parameter estimates obtained from the IRT model used. As a result, because they are weighted by item parameters, theta score estimates often show more variability than summed scores. As we noted above, they also can be interpreted in the standard normal framework; because they are given in a standard normal metric, we can use our knowledge of the standard normal distribution to make score comparisons across individuals. Lastly, theta can be used in statistical procedures and model testing.

== Scale characteristic curve
<scale-characteristic-curve>
Once model-based theta score estimates are computed, it can be useful to transform those estimates into the original scale metric. A scale characteristic function provides a means of transforming estimated theta scores to expected true scores in the original scale metric. This transformation back into the original scale metric provides a more familiar frame of reference for interpreting scores @baker_kim_2017. In this study, expected true scores refer to scores on the SCS scale metric (4 to 20) that are expected as a function of estimated student theta scores.

The following lists some important elements of true score estimation:

- Theta Scores: As we discussed above, an EAP theta score represents a respondent's estimated trait level on the SCS scale. Because it is expressed in standard normal units,is has no inherent unit of measurement besides its position relative to other theta scores.

- True Scores: True scores, in this context, represent the expected score a respondent would obtain on the SCS if there were no measurement error. In IRT, true scores are expressed on the original scale metric. In our case, the total score range is 4 - 20.

- Scale Characteristic Curve (SCC): The SCC is a graphical representation of the relationship between theta scores and their corresponding expected true scores on the measurement scale (in our case the SCS). It essentially shows how the probability of the the SCS overall expected score changes as the estimated theta score changes.

\*Transformation: By using the SCC, you can plug in a theta score and find the corresponding expected true score on the original scale. This allows you to translate the abstract theta score into a more familiar and interpretable score within the original measurement context.

The code to produce the following plot uses another R graphics system called ggplot2. As you can see it is fairly complicated so we don't explain it in detail. The ggplot2 package is very popular and can produce a variety of helpful graphic displays.

#Skylighting(([#FunctionTok("library");#NormalTok("(ggplot2)");],
[#NormalTok("Theta ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("matrix");#NormalTok("(");#FunctionTok("seq");#NormalTok("(");#SpecialCharTok("-");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(", .");#DecValTok("01");#NormalTok("))");],
[#NormalTok("expected ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("expected.test");#NormalTok("(mod1, Theta)");],
[#NormalTok("X ");#OtherTok("<-");#NormalTok(" Theta");],
[#NormalTok("Y ");#OtherTok("<-");#NormalTok(" expected");],
[#NormalTok("DF ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("data.frame");#NormalTok("(X, Y)");],
[#CommentTok("# vertical line");],
[#NormalTok("vsegment ");#OtherTok("<-");#NormalTok(" ");#ControlFlowTok("function");#NormalTok("(x, X, Y) {");],
[#NormalTok("  ");#FunctionTok("geom_segment");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" x, ");#AttributeTok("xend =");#NormalTok(" x, ");#AttributeTok("y =");#NormalTok(" ");#SpecialCharTok("-");#ConstantTok("Inf");#NormalTok(", ");#AttributeTok("yend =");#NormalTok(" ");#FunctionTok("approx");#NormalTok("(X, Y, x)");#SpecialCharTok("$");#NormalTok("y),");],
[#NormalTok("               ");#AttributeTok("linetype =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("colour =");#NormalTok(" ");#StringTok("\"blue\"");#NormalTok(")  ");],
[#NormalTok("}");],
[#CommentTok("# horizontal line");],
[#NormalTok("hsegment ");#OtherTok("<-");#NormalTok(" ");#ControlFlowTok("function");#NormalTok("(x, X, Y) {");],
[#NormalTok("  ");#FunctionTok("geom_segment");#NormalTok("(");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#SpecialCharTok("-");#ConstantTok("Inf");#NormalTok(", ");#AttributeTok("xend =");#NormalTok(" x, ");#AttributeTok("y =");#NormalTok(" ");#FunctionTok("approx");#NormalTok("(X, Y, x)");#SpecialCharTok("$");#NormalTok("y, ");],
[#NormalTok("                   ");#AttributeTok("yend =");#NormalTok(" ");#FunctionTok("approx");#NormalTok("(X, Y, x)");#SpecialCharTok("$");#NormalTok("y),");],
[#NormalTok("               ");#AttributeTok("linetype =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");#AttributeTok("colour =");#NormalTok(" ");#StringTok("\"blue\"");#NormalTok(")  ");],
[#NormalTok("}");],
[#NormalTok("myplot ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("ggplot");#NormalTok("(");#AttributeTok("data =");#NormalTok(" DF,");],
[#NormalTok("                 ");#FunctionTok("aes");#NormalTok("(");#AttributeTok("x =");#NormalTok(" X,");],
[#NormalTok("                     ");#AttributeTok("y =");#NormalTok(" Y)) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_point");#NormalTok("(");#AttributeTok("size =");#NormalTok(" ");#DecValTok("1");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("geom_line");#NormalTok("(");#AttributeTok("colour =");#NormalTok(" ");#StringTok("\"blue\"");#NormalTok(", ");#AttributeTok("linewidth =");#NormalTok(" ");#DecValTok("1");#NormalTok(") ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("vsegment");#NormalTok("(");#DecValTok("0");#NormalTok(", X, Y) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("hsegment");#NormalTok("(");#DecValTok("0");#NormalTok(", X, Y) ");#SpecialCharTok("+");],
[#NormalTok("  ");#FunctionTok("labs");#NormalTok("(");#AttributeTok("x =");#NormalTok(" ");#StringTok("\"Theta\"");#NormalTok(", ");#AttributeTok("y =");#NormalTok(" ");#StringTok("\"Expected True Score\"");#NormalTok(")");],
[#NormalTok("myplot ");#SpecialCharTok("+");#NormalTok(" ");#FunctionTok("theme_classic");#NormalTok("()");],));
#align(center)[#box(image("IRT2_files/figure-typst/unnamed-chunk-23-1.svg"))]
The scale characteristic function can be graphically displayed as shown above. It has a straightforward use; for any given estimated theta score we can easily find a corresponding expected true score in the sum scale score metric. For example, an estimated theta score of 0 would translate into an expected true score of 16. These true score transformations often are of interest in practical situations where scale users are not familiar with theta scores. Also, true score estimates can be used in other important statistical analyses and are often improvements over traditional summed scores.

Although the model-based EAP scoring and model-based true score scoring offer substantive improvements over traditional sum score scoring, there are some challenges. Foremost among the challenges is that specialized software is required for the model-based approaches. You need software that will conduct IRT modeling and that can generate EAP scores. The #emph[mirt] package is excellent and is free.

== Summary
<summary-2>
The overall conclusion we reach about the SCS based on our IRT analysis is that the scale is a plausible measure of school connectedness. What follows is a brief summary of our conclusions.

+ The SCS measures a general construct (latent trait) of school connectedness. Both model fit and item fit indexes were acceptable.
+ Each SCS item had a substantive relationship with school connectedness. Items slope parameters indicated they were able to differentiate respondents with different levels of the construct. Connect.3 -- I feel like I am part of this school -- was the most informative item. Connect.1 -- I feel close to people at this school -- was the least informative item.
+ Threshold parameters indicated that SCS items tend to measure lower levels of the school connectedness latent trait. This result is common in situations where most of the endorsements to items are in the positive end of the response scale (e.g., #emph[Agree] and #emph[Strongly Agree]). The scale development implication of this finding is that items which measure higher levels of school connectedness should be considered.
+ Scale information, conditional standard errors, and conditional reliability all operate best in the -2 to +1 theta range. Score estimates are more precise in this range than at the tails.
+ Reliability indexes were similar and acceptable (alpha = .76, marginal reliability = .79, and empirical reliability = .78).
+ A sum score for the scale is defensible. The item slopes and loadings were acceptably large (\>= .50). EAP scores estimates have some desirable characteristics that make them more attractive for applied use, e.g., greater variability, normally distributed, etc. Finally, estimated true scores are model-based and are expressed the the original score metric. They can be useful when users are not as familiar with theta score terminology @baker_kim_2017.

== References
<references-6>
= Differential Item Functioning and Differential Test Functioning
<differential-item-functioning-and-differential-test-functioning>
== Introduction
<introduction-8>
A compelling argument can be made about the need for social work measurement researchers to focus on assessing how items and scales used in practice measure constructs equivalently in different populations @nugent_2017@unick_stone_2010. Social work researchers who use scales to build statistical models or practitioners who use scales to identity clinically relevant disorders need to ensure that these and other measurement tasks use items and scales that are free from possible bias or undesirable differential functioning. Given the diversity of social work populations and the stakes of the data-informed decisions practitioners must make in assessments, planning, and evaluation at all levels of practice, ensuring measurement equivalence is imperative @nugent_2017.

Differential functioning refers to the condition where factors other than the construct of interest influences responses to an item in a scale. Measures do not display differential functioning (e.g., are invariant) if it is safely assumed that respondents with the same standing on the construct (latent variable) of interest respond to items in the same way. If any item contains construct-irrelevant variance due to, say, group membership, then a statistical test using this item is confounded by the group membership differential functioning and conclusions based on the test would be inaccurate @li_zumbo_2009. Further, item differential functioning can accumulate to the scale level @chalmers_2016, the consequence of which is that the scale is confounded by differential functioning and statistical tests (e.g., a test comparing group means) will contain artifacts related to group membership that compromise conclusions made about true group differences.

On a more fundamental level, item and scale differential functioning compromise measurement validity. The most recent Standards for Educational and Psychological Testing @aera_standards_2014 stresses that validity refers to the degree to which evidence supports the interpretation of scores for proposed uses of tests and scales. Differential item functioning is a key element in the discussion relating to validity evidence based on the internal structure of a test or scale (p.~16) and in the discussion about test and scale fairness as a lack of measurement bias (pp.~51-52). In sum, the Standards clearly stress the importance of assessing differential item and test or scale functioning in developing evidence for validity.

== Key Concepts in an IRT DIF/DTF Analysis
<key-concepts-in-an-irt-difdtf-analysis>
There are three important concepts that underpin our two-stage approach to assessing differential item functioning (DIF) and differential test functioning (DTF): anchor items, likelihood ratio tests, and effect sizes@nugent_2017@meade_wright_2012.

=== Anchor Items
<anchor-items>
Anchor items are items that are assumed to be fair, meaning they do not show differential item functioning between groups. They act as a common, unbiased reference point across groups, allowing for the detection of DIF in the remaining, non-anchor items. They play a pivotal role in a DIF analysis as follows:

- The scores on anchor items are used to put all respondents on the same trait scale (let's call it ability), regardless of which group they belong to (this is called setting the metric)
- Anchor items allow us to control for ability --- by looking at a respondent's performance on the anchor items, you can estimate their true ability level
- Anchor items then help us in the identification of DIF --- after controlling for ability using the anchor items, you can then see if another item is answered differently by people with the same ability level from different groups. If they do answer differently, that item is likely showing DIF. (Note: this is the logic of likelihood ratio tests).

The importance of carefully identifying accurate anchor items cannot be overstated. Without a stable anchor item set, it is impossible to tell if a difference in scores is due to a real difference in ability or because the scale itself is biased against one group.

=== Likelihood Ratio Tests
<likelihood-ratio-tests>
Likelihood ratio tests (LRTs) are a staple for assessing DIF/DTF in the IRT context. To understand the likelihood ratio test for DIF, think of it as comparing two statistical models to see which one better explains your data. A likelihood ratio test compares the fit of two nested models --- a #strong[compact] or #strong[reduced] model which restricts item parameters to be equal for groups being compared vs.~a #strong[full] or #strong[augmented] model where item parameters are allowed to vary in the groups of interest. The likelihoods of each model are computed and the ratio of those likelihoods is compared. The likelihood statistic (often represented as #emph[G]#super[2]) is computed. Under the null hypothesis (no DIF), the #emph[G]#super[2] test statistic approximately follows a #emph[X]#super[2] distribution and generates a p-value. If the p-value is significant (say, less than .05), it suggests that the augmented model (allowing for DIF) provides a significantly better fit than the compact model (assuming no DIF). In this instance you would reject the null hypothesis of no DIF, and conclude there is item DIF. Conversely, if the p-value is not significant, you would fail to reject the null hypothesis and would conclude there is no significant DIF.

=== Effect Sizes
<effect-sizes>
The prior likelihood ratio tests use a traditional p-value interpretation to flag DIF for an item. The logic behind this interpretation is similar to the use of a p-value in a traditional null hypothesis statistical test situation where a relationship is deemed to be statistically significant if a p-value falls below some specified threshold. There are well-known criticisms of this logic not least of which is that it characterizes a statistical relationship as a simple dichotomy --- as statistically significant or not statistically significant.

Effect sizes evolved to address this dichotomous line of reasoning by characterizing statistical relationships as lying on a continuum, that is, relationships that could be characterized by measures of size or magnitude @cohen_1992. Meade made the case that both DIF and DTF should be thought as lying on a continuum and developed a set of functions and procedures to express those relationships @meade_2010.

== The Analysis
<the-analysis-2>
We used a structured approach to our analysis based on a recommended two-stage process @tay_2015. The two stages in the process are:

- #strong[Exploratory Stage:] In this stage, we use a standard DIF detection method --- the likelihood ratio test --- with a free baseline approach. In this step, item parameters (e.g., discrimination and difficulty) are estimated for two groups (in our case white and other race) while treating all items as potentially DIF items. This analysis identifies a preliminary set of items that appear to be functioning differently.It is sometimes referred to as an all-others-as-anchors stage.
- #strong[Confirmatory/Anchored Stage:] This is a more accurate assessment of possible item DIF. In this stage, items identified as non-DIF in the first stage are used as anchor items. This anchor set provides a clean, unbiased reference point for estimating the latent trait for both groups. Using this refined latent trait estimate, the DIF analysis is re-run, providing a more reliable detection of which items truly exhibit DIF.

This two-stage DIF process improves DIF detection in the following ways:

- #strong[Reduces Type 1 Error:] A traditional, single-step anchor-based DIF analysis can suffer from inflated Type 1 error rates (finding item DIF when there is no DIF or false positives). The two-stage approach minimizes the risk of Type 1 error by ensuring that a more purified anchor set is used in the second stage.
- #strong[Increases Power:] By using a higher quality anchor set, the two-stage process increases statistical power, meaning it is better able to detect true DIF effects (finding item DIF when there is DIF).
- #strong[Provides a More Robust Anchor Set:] The two-stage method provides a systematic, data-driven way to select a robust anchor set, unlike methods that rely on expert judgment or simple use all items as anchors. There is evidence that using a single, highly discriminating anchor item can enhance the power of DIF detection (as in this study).
- #strong[Addresses Differential Test Functioning (DTF):] The two-stage process can also be extended to assess differential test (or scale) functioning. DTF is the cumulative effect of item DIF on the total test or scale score. This is a particular strength of IRT DIF-DTF methods.

The steps in the process are as follows: (The annotated R code necessary to run the steps that we use in the analysis is available in #cite(<meade_2020>, form: "prose")).

+ Stage 1

- Compute a baseline model
- Compute an all-other-as-anchors model

#block[
#set enum(numbering: "1.", start: 2)
+ Stage 2
]

- Compute a new baseline model using new anchor items
- Conduct a final invariance test

#block[
#set enum(numbering: "1.", start: 3)
+ Effect sizes
]

- Compute effect sizes
- Examine item and scale plots

=== The Scale
<the-scale-2>
The Academic Motivation Scale (AMS) is composed of six questions presented to respondents as follows:

+ I have a positive attitude towards school
+ I feel I have made the most of my school experiences so far
+ I like the challenges of learning new things in school
+ I am confident in my ability to manage my schoolwork
+ I feel my school experience is preparing me well for adulthood
+ I have enjoyed my school experiences so far.

The ordinal response scale for each item is #emph[Strongly disagree] (1), #emph[Disagree] (2), #emph[Neither agree or disagree] (3), #emph[Agree] (4), and #emph[Strongly agree] (5). The summary scale score is a total of the six items resulting in a 6 to 30 scale score range with higher scores corresponding to higher levels of perceived academic motivation.

The data used in this study came from 3,221 seventh grade students in seventeen school districts in a large mid-western US urban county. The data were collected as a part of a coordinated, county-wide effort to identify academic, social, and emotional needs of seventh grade students and data collection processes followed consent procedures prescribed in each district.

In this vignette, we examined possible AMS differential functioning for race. Since there is evidence that perceptions of academic motivation may vary by race, any academic motivation measurement strategy should seek to understand how items and the scale may not be equivalent across racial groups @bean_2022.

=== Preliminaries: Load Package(s) and Data File(s)
<preliminaries-load-packages-and-data-files>
We use the #emph[mirt] package @chalmers_2012, the #emph[psych] package @revelle_2025, and the #emph[lessR] package @lessR_2021 for the analysis. We use the #emph[library] function to load the packages.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(psych)");],
[#FunctionTok("library");#NormalTok("(lessR)");],
[#FunctionTok("library");#NormalTok("(mirt)");],));
]
In the analysis, we use two separate data files---one for white students and one for other race students. The syntax for creating the files needed for the analysis is as follows:

- First, we create a #strong[white] object by reading in the #strong[white.csv] file (you have seen this syntax before)
- Next, we create an #strong[other] object by reading in the #strong[other\_race.csv] file
- The #strong[whiteN \<- 2220] and #strong[otherN \<- 1001] commands set the sample sizes
- The #strong[group] object is created as a vector of labels using the #strong[rep] function. It says to create a #strong[Reference] label 2220 times and to create a #strong[Focal] label 1001 times
- Finally, the #strong[dat] object is created by using the #strong[rbind] function to stack the #strong[white] and #strong[other] data sets on top of each other

#block[
#Skylighting(([#NormalTok("white ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"white.csv\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[],
[#NormalTok("other ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"other_race.csv\"");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[],
[#NormalTok("WhiteN ");#OtherTok("<-");#NormalTok(" ");#DecValTok("2220");],
[#NormalTok("OtherN ");#OtherTok("<-");#NormalTok(" ");#DecValTok("1001");],
[],
[#NormalTok("group ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#FunctionTok("rep");#NormalTok("(");#StringTok("'Reference'");#NormalTok(", ");#AttributeTok("times =");#NormalTok(" WhiteN), ");],
[#NormalTok("           ");#FunctionTok("rep");#NormalTok("(");#StringTok("'Focal'");#NormalTok(", ");#AttributeTok("times =");#NormalTok(" OtherN))");],
[],
[#NormalTok("dat ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("rbind");#NormalTok("(white, other)");],));
]
=== Stage 1
<stage-1>
Once our data sets are in order, we commence with the analysis process.

==== Baseline Model
<baseline-model>
We start by computing the baseline model using the #strong[multipleGroup] function in #emph[mirt]. The arguments we use are:

- #strong[data = dat] indicates we are using the multiple group data set we created above
- #strong[model = 1] indicates we are a fitting a one factor model
- #strong[group = group] indicates we are using the group labels we specified above
- #strong[invariance = c(colnames(dat), 'free\_means', 'free\_var')] is a little more complicated. The #strong[colnames(dat)] indicates we are using all the items in the data set. The #strong[free\_means] and #strong[free\_var] arguments indicate that the mean and variance should be freely estimated in the focal group and that the reference group mean should be set to 0 and the reference group mean should be set to 1.

We designate the object created by the function as #strong[model.constrained] and pass it to the #strong[coef(model.constrained, simplify = TRUE)\[\[1\]\]\[\[1\]\])] to list the item parameters. Note that item parameters are set to be equal for both group so only one set of constrained parameters is listed.

#block[
#Skylighting(([#NormalTok("model.constrained ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("multipleGroup");#NormalTok("(");#AttributeTok("data =");#NormalTok(" dat, ");],
[#NormalTok("                                   ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("                                   ");#AttributeTok("group =");#NormalTok(" group, ");],
[#NormalTok("                                   ");#AttributeTok("invariance =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#FunctionTok("colnames");#NormalTok("(dat), ");],
[#NormalTok("                                                  ");#StringTok("'free_means'");#NormalTok(", ");],
[#NormalTok("                                                  ");#StringTok("'free_var'");#NormalTok("),");],
[#NormalTok("                                   ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],
[#NormalTok("(constrained.parameters ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("coef");#NormalTok("(model.constrained, ");],
[#NormalTok("                               ");#AttributeTok("simplify =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") [[");#DecValTok("1");#NormalTok("]][[");#DecValTok("1");#NormalTok("]])");],));
#block[
#Skylighting(([#NormalTok("             a1       d1       d2        d3        d4");],
[#NormalTok("Item.1 1.785103 4.536241 2.810373 1.0491902 -2.320464");],
[#NormalTok("Item.2 1.405057 4.492453 2.457077 0.8963637 -1.827414");],
[#NormalTok("Item.3 1.371831 3.845870 2.316529 0.6782810 -1.719132");],
[#NormalTok("Item.4 1.499512 5.134301 3.324988 1.5688418 -1.447044");],
[#NormalTok("Item.5 1.604955 4.462398 3.034092 1.2907860 -1.268084");],
[#NormalTok("Item.6 1.834963 4.303620 2.972713 1.2902166 -1.647700");],));
]
]
==== All-Others-As-Anchors
<all-others-as-anchors>
In this step, each item is tested by freeing its parameters and comparing it with all of the other items which serve as anchor items (thus the all-items-as-anchors name). For this analysis, we use the #strong[DIF] function in #emph[mirt] with the following arguments;

- #strong[MGmodel = model.constrained] tells #emph[mirt] to use the multiplGroup baseline object
- #strong[which.par = = c('a1','d1','d2','d3','d4')] indicates we want all item parameters tested for DIF
- #strong[scheme = 'drop'] means you start with a model where parameters are already freely estimated across groups and then test for DIF by adding restrictions to see which items show DIF
- #strong[seq\_stat = .05] is a parameter that sets the significance level for the sequential testing of DIF

The #strong[get.dif.items] function parses the DIF output and identifies and lists both DIF items and non-DIF items that we will use in the next Stage.

#block[
#Skylighting(([#NormalTok("dif.drop ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("DIF");#NormalTok("(");#AttributeTok("MGmodel =");#NormalTok(" model.constrained, ");],
[#NormalTok("                ");#AttributeTok("which.par =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("'a1'");#NormalTok(",");#StringTok("'d1'");#NormalTok(",");#StringTok("'d2'");#NormalTok(",");#StringTok("'d3'");#NormalTok(",");#StringTok("'d4'");#NormalTok("), ");],
[#NormalTok("                ");#AttributeTok("scheme =");#NormalTok(" ");#StringTok("'drop'");#NormalTok(", ");],
[#NormalTok("                ");#AttributeTok("seq_stat =");#NormalTok(" .");#DecValTok("05");#NormalTok(")");],
[#FunctionTok("get.dif.items");#NormalTok("(");#AttributeTok("f.data =");#NormalTok(" dif.drop, ");],
[#NormalTok("              ");#AttributeTok("p.val =");#NormalTok(" .");#DecValTok("05");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("$dif_items");],
[#NormalTok("           AIC     X2 df     p sig");],
[#NormalTok("Item.1  -6.815 16.815  5 0.005 dif");],
[#NormalTok("Item.2 -17.234 27.234  5     0 dif");],
[#NormalTok("Item.3 -34.140  44.14  5     0 dif");],
[#NormalTok("Item.5  -1.412 11.412  5 0.044 dif");],
[#NormalTok("Item.6  -8.280  18.28  5 0.003 dif");],
[],
[#NormalTok("$no_dif");],
[#NormalTok("         AIC    X2 df     p    sig");],
[#NormalTok("Item.4 2.451 7.549  5 0.183 no_dif");],
[],
[#NormalTok("$warnings");],
[#NormalTok("[1] \"\"");],));
]
]
The output from the #strong[get.dif.items] listed above is straightforward. In the first section we see that five items (Item.1, Item.2, Item.3, Item.5, Item.6) were identified as DIF items (each item had a statistically significant p-value). One item (Item.4) was flagged as the only non-DIF item (it had a non-significant p-value).

=== Stage 2
<stage-2>
In this stage, we integrate the results from the all-others-as-anchors results.

==== Specify a new Baseline Model Using Anchor Items
<specify-a-new-baseline-model-using-anchor-items>
The following commands are used to specify the new baseline model we will use for the final invariance test. The importance of this model is that we will be using non-DIF items (only one here - Item.4) as anchors.

First, we create a new object called #strong[itemnames \<- colnames(dat)] which specifies that we will be using all of the items. The #strong[anc.items \<- itemnames\[c(4)\]] syntax creates another object that specifies the items we will use as anchors (again, Item.4). Finally, the #strong[test.items \<- itemnames\[c(1,2,3,5,6)\]] syntax specifies the items we want to test for DIF using the revised anchor items.

Again, we use use the #strong[multipleGroup] function. The arguments we use are:

- #strong[data = dat] indicates we are using the multiple group data set we created above
- #strong[model = 1] indicates we are a fitting a one factor model
- #strong[group = group] indicates we are using the group labels we specified above
- #strong[invariance = c(anc.items, 'free\_means', 'free\_var')] is a little more complicated. The #strong[anc.items] indicates we are using just the anchor items to test for invariance. The #strong[free\_means] and #strong[free\_var] arguments indicate that the mean and variance should be freely estimated in the focal group and that the reference group mean should be set to 0 and the reference group mean should be set to 1.
- #strong[verbose = FALSE] means that #emph[mirt] should suppress the iteration steps in the output.

#block[
#Skylighting(([#NormalTok("itemnames ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("colnames");#NormalTok("(dat)");],
[#NormalTok("anc.items ");#OtherTok("<-");#NormalTok(" itemnames[");#FunctionTok("c");#NormalTok("(");#DecValTok("4");#NormalTok(")] ");],
[#NormalTok("test.items ");#OtherTok("<-");#NormalTok(" itemnames[");#FunctionTok("c");#NormalTok("(");#DecValTok("1");#NormalTok(",");#DecValTok("2");#NormalTok(",");#DecValTok("3");#NormalTok(",");#DecValTok("5");#NormalTok(",");#DecValTok("6");#NormalTok(")] ");],
[],
[#NormalTok("model_anchor ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("multipleGroup");#NormalTok("(");#AttributeTok("data =");#NormalTok(" dat, ");],
[#NormalTok("                              ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("                              ");#AttributeTok("group =");#NormalTok(" group,");],
[#NormalTok("                              ");#AttributeTok("invariance =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(anc.items, ");],
[#NormalTok("                                             ");#StringTok("'free_means'");#NormalTok(", ");],
[#NormalTok("                                             ");#StringTok("'free_var'");#NormalTok("),");],
[#NormalTok("                              ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
]
The output from this step is not that interesting so we do not need to show it here. It is passed to the next round of DIF.

==== Final Invariance Tests
<final-invariance-tests>
For this analysis, again we use the #strong[DIF] function with the following arguments;

- #strong[MGmodel = model\_anchor] tells #emph[mirt] to use the multipleGroup new baseline object we computed in the prior step
- #strong[which.par = = c('a1','d1','d2','d3','d4')] indicates we want all item parameters tested for DIF
- #strong[items2test] indicates that we want our five DIF items test again using the new anchor item (Item.4)
- #strong[p.adjust = "BH"] indicates that our multiple p-value comparisons should be corrected using the Benjamini-Hochberg multiple comparison test

The #strong[get.dif.items] function parses the DIF output and identifies and lists our final DIF items and non-DIF items.

#block[
#Skylighting(([#NormalTok("dif.anchor ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("DIF");#NormalTok("(");#AttributeTok("MGmodel =");#NormalTok(" model_anchor, ");],
[#NormalTok("                  ");#AttributeTok("which.par =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("'a1'");#NormalTok(",");#StringTok("'d1'");#NormalTok(",");#StringTok("'d2'");#NormalTok(",");#StringTok("'d3'");#NormalTok(",");#StringTok("'d4'");#NormalTok("), ");],
[#NormalTok("                  ");#AttributeTok("items2test =");#NormalTok(" test.items, ");],
[#NormalTok("                  ");#AttributeTok("p.adjust =");#NormalTok(" ");#StringTok("\"BH\"");#NormalTok(")");],
[#FunctionTok("get.dif.items");#NormalTok("(");#AttributeTok("f.data =");#NormalTok(" dif.anchor, ");],
[#NormalTok("              ");#AttributeTok("p.val =");#NormalTok(" .");#DecValTok("05");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("$dif_items");],
[#NormalTok("           AIC     X2 df     p sig");],
[#NormalTok("Item.1  -2.613 12.613  5 0.027 dif");],
[#NormalTok("Item.2  -9.355 19.355  5 0.002 dif");],
[#NormalTok("Item.3 -19.446 29.446  5     0 dif");],
[#NormalTok("Item.5  -1.485 11.485  5 0.043 dif");],
[#NormalTok("Item.6  -8.980  18.98  5 0.002 dif");],
[],
[#NormalTok("$no_dif");],
[#NormalTok("[1] AIC X2  df  p   sig");],
[#NormalTok("<0 rows> (or 0-length row.names)");],
[],
[#NormalTok("$warnings");],
[#NormalTok("[1] \"\"");],));
]
]
The output from the #strong[get.dif.items] listed above indicates that the five items (Item.1, Item.2, Item.3, Item.5, Item.6) we detected as DIF items in the first stage are also DIF items in this stage using Item.4 as the anchor item.

=== Compute Effect Sizes
<compute-effect-sizes>
A few comments about these measures are in order since they represent an important feature of the Meade framework. The prior likelihood ratio tests use a traditional p-value interpretation to flag DIF for an item. The logic behind this interpretation is similar to the use of a p-value in a traditional null hypothesis statistical test situation where a relationship is deemed to be statistically significant if a p-value falls below some specified threshold. As we noted above, here are well-known criticisms of this logic not least of which is that it characterizes a statistical relationship as a simple dichotomy --- as statistically significant or not statistically significant. Effect sizes evolved to address this dichotomous line of reasoning by characterizing statistical relationships as lying on a continuum, that is, relationships that could be characterized by measures of size or magnitude. As noted above, Meade made the case that both DIF and DTF should be thought as lying on a continuum and developed a set of functions and procedures to express those relationships @meade_2010.

In the Meade framework, two types of continuous scale effect sizes are computed --- mean differences and standardized mean differences. Mean differences are just that, differences between means expressed in the actual metric of the measures involved. Standardized mean differences are mean differences divided by a standard deviation and are, therefore, expressed in a z-score like metric. In the Meade framework, standardized mean differences are similar to the popular Cohen's d effect size.

Developing DIF/DTF effect sizes in the IRT modeling process proceeds as follows. Once an acceptable GRM model has been fit, item parameters (a-parameters, b-parameters) are then be used to estimate two sets of scores for respondents that are optimal from the standpoint that they are weighted by the model parameter values. The first set of scores are estimated θ scores which are expressed in a standard normal metric. A second set of scores, called expected scores, are transformations of the estimated θ scores. The importance of these scores is that they are expressed in the original item (0 to 4 scale) and scale (0 to 24 scale) metrics. Group mean differences in expected scores are the basis for effect sizes used in this step of the Meade framework.

Focal group θ estimates play a pivotal role in developing expected scores for group comparisons. These scores are the common metric used to compute both focal group and reference group expected scores. Essentially, focal group item parameters and reference group item parameters are used to estimate expected scores using focal group estimated θ scores. The logic of the process is straightforward; If items do not display DIF, expected scores for each group will be close in value. Mean difference and standardized mean differences effect sizes provide statistical examination of differential functioning and various item and scale plots provide a visual indication of the extent to which differential functioning is present.

==== Item-Level Effect Sizes
<item-level-effect-sizes>
We start first by computing item-level effect sizes using the #strong[empirical\_ES] function in #emph[mirt]. The #strong[mod = model\_anchor] argument indicates we want to use the #strong[model\_anchor] object we created in the final DIF run, the #strong[plot = FALSE] suppresses plotting and indicates we want to see actual effect size values, and the #strong[as.table = TRUE] argument indicates that we want effect sizes displayed in a table.

#block[
#Skylighting(([#FunctionTok("empirical_ES");#NormalTok("(");#AttributeTok("mod =");#NormalTok(" model_anchor, ");],
[#NormalTok("             ");#AttributeTok("plot =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("             ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");],));
#block[
#Skylighting(([#NormalTok("         SIDS  UIDS   SIDN  UIDN   ESSD theta.of.max.D  max.D mean.ES.foc");],
[#NormalTok("Item.1  0.001 0.064 -0.006 0.072  0.002         -2.255 -0.301       2.775");],
[#NormalTok("Item.2  0.049 0.106  0.042 0.115  0.095         -3.032 -0.418       2.804");],
[#NormalTok("Item.3 -0.195 0.195 -0.192 0.192 -0.339          0.737 -0.209       2.687");],
[#NormalTok("Item.4  0.000 0.000  0.000 0.000  0.000          0.067  0.000       3.010");],
[#NormalTok("Item.5 -0.051 0.057 -0.054 0.061 -0.089         -2.535 -0.290       2.954");],
[#NormalTok("Item.6 -0.050 0.087 -0.058 0.100 -0.079         -2.214 -0.516       2.880");],
[#NormalTok("       mean.ES.ref");],
[#NormalTok("Item.1       2.774");],
[#NormalTok("Item.2       2.755");],
[#NormalTok("Item.3       2.882");],
[#NormalTok("Item.4       3.010");],
[#NormalTok("Item.5       3.005");],
[#NormalTok("Item.6       2.930");],));
]
]
Meade @meade_2010 provides a description and discussion about all the effect sizes listed above. For our purposes, we focus on the #strong[ESSD] (expected score standardized difference) which is, as we noted above, a standardized mean difference effect size which can be interpreted as a Cohen's d coefficient. It is expressed in standard deviation units and can, therefore, have a negative or positive sign. For example, the ESSD = -.339 for item 3 can be interpreted as other race students are .339 standard deviation units below white students with equal estimated θ scores. Cohen provided a general framework for interpreting the magnitude of standardized mean differences, e.g., “small” (\~.2), “medium” (\~.5), and “large” (\~.8). Thus, all the DIF items had small effect sizes.

==== Scale-level Effect Sizes
<scale-level-effect-sizes>
Next We compute scale-level effect sizes again using the #strong[empirical\_ES] function in #emph[mirt]. The #strong[mod = model\_anchor] argument indicates we want to use the #strong[model\_anchor] object we created in the final DIF run, the #strong[DIF = FALSE] argument indicates we want scale-level coefficients and the #strong[plot = FALSE] suppresses plotting.

#block[
#Skylighting(([#FunctionTok("empirical_ES");#NormalTok("(");#AttributeTok("mod =");#NormalTok(" model_anchor, ");],
[#NormalTok("             ");#AttributeTok("DIF =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("             ");#AttributeTok("plot =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(") ");],));
#block[
#Skylighting(([#NormalTok("          Effect Size       Value");],
[#NormalTok("1                STDS -0.24590306");],
[#NormalTok("2                UTDS  0.50930787");],
[#NormalTok("3              UETSDS  0.32346455");],
[#NormalTok("4               ETSSD -0.07313932");],
[#NormalTok("5         Starks.DTFR -0.26828101");],
[#NormalTok("6               UDTFR  0.54185207");],
[#NormalTok("7              UETSDN  0.35779758");],
[#NormalTok("8 theta.of.max.test.D -2.25518999");],
[#NormalTok("9           Test.Dmax -1.60766548");],));
]
]
In this output, we are interested in the ETSSD (expected test score standardized difference) which also is defined as a Cohen's d effect size. The ETSSD value of -.073 indicates that, on the average, the other race group scores are .073 are standard deviation units below white group scores. This is considered a small effect size.

=== Plots
<plots>
A strength of IRT is the ability to visually examine item and scale characteristics using various plots. These plots display how each item and the total scale relate to the latent trait across trait values. Plots can be extended to visualize both DIF and DTF as follows.

==== Item-level Plots
<item-level-plots>
First, we examine DIF via the #strong[empirical\_ES] function using #strong[mod = model\_anchor], #strong[plot = TRUE], and #strong[as.table = TRUE] arguments.

#Skylighting(([#FunctionTok("empirical_ES");#NormalTok("(");#AttributeTok("mod =");#NormalTok(" model_anchor, ");],
[#NormalTok("             ");#AttributeTok("plot =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("             ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");],));
#box(image("DIF_DTF_files/figure-typst/unnamed-chunk-10-1.svg"))

In the above plots, group trace lines are displayed for each item. A way to think about these trace lines is that there is no DIF if the lines completely overlay each other (e.g., Item.4). The further apart the lines are, the more there is DIF. The group trace lines in our plot do not substantially differ (there are some small differences), thus the small ESSD values we saw in the above output.

==== scale-level plot
<scale-level-plot>
Next, we examine DTF via the #strong[empirical\_ES] function using #strong[mod = model\_anchor], #strong[plot = TRUE], and #strong[DIF = FALSE] arguments.

#Skylighting(([#FunctionTok("empirical_ES");#NormalTok("(");#AttributeTok("mod =");#NormalTok(" model_anchor, ");],
[#NormalTok("             ");#AttributeTok("DIF =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("             ");#AttributeTok("plot =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#box(image("DIF_DTF_files/figure-typst/unnamed-chunk-11-1.svg"))

In the above plot, group trace lines are displayed for the scale. Again. a way to think about these trace lines is that there is no DTF if the lines completely overlay each other. The group trace lines in our plot do not substantially differ, thus the small EESSD values we saw in the above output.

== Conclusions
<conclusions-1>
The primary goal of this vignette was to describe an IRT-based DIF/DTF analysis of the Academic Motivation Scale. Our overall conclusion is that the AMS appears to operate the similarly across race groups on both the item level and the scale level.

In Stage 1, we computed likelihood ratio tests using an all-other-as-anchors method. Five of the six items were identified as possible DIF items:

- I have a positive attitude towards school
- I feel I have made the most of my school experiences so far
- I like the challenges of learning new things in school
- I feel my school experience is preparing me well for adulthood
- I have enjoyed my school experiences so far.

One item --- I am confident in my ability to manage my schoolwork --- was identified as a non\_DIF item and was then used as an anchor item in the next round of likelihood ratio tests. The five items identified in Stage 1 as DIF items were also identified as DIF items in the second round of LRTs (Stage 2).

Further, the standardized mean difference effect sizes were small. This finding is important because it can be the case that small item differential functioning can accumulate across items and have a pronounced impact on the differential functioning of the scale composed of those items. We did not see evidence of accumulated DIF in our DTF assessment.

An important consequence of determining that the AMS appears to operate similarly for our race groups is that we can have increased confidence that results from statistical procedures are not confounded by DIF/DTF. For example, say we use the scale in a school-wide needs assessment and decide to determine if academic motivation differs for white and other race students by using a t-test of the difference between means. Say we find a statistically significant difference between the groups indicating that other race students tend to have higher academic motivation scores, on the average, than white students. Further, we compute a standardized mean difference effect size and find that the difference between groups is both statistically and practically significant. Because of minimal gender DIF/DIF found in this study, we can conclude that the academic motivation difference between race groups is a substantive difference, not an artifact of DIF/DIF.

== References
<references-7>
= Bifactor Analysis
<bifactor-analysis>
== Introduction
<introduction-9>
In this chapter, we introduce a powerful method --- bifactor analysis --- useful for assessing the dimensionality and reliability of measurement tools that have a complicated data structure. The main strength of a bifactor analysis lies in its ability to simultaneously model a general, over-arching factor along side multiple, independent group (aka specific or subscale) factors. Many measurement scales have a structure that can be successfully modeled using bifactor methods. For example, clinical scales frequently are designed to measure both levels of an overall construct and subscales designed to measure more specific dimensions of a potential disorder. For example, the popular Center for Epidemiogical Studies - Depression (CES-D) is a 20 item scale designed to assess a general factor of depression. In addition, the CES-D items are divided into four primary subscales that can also be scored and interpreted:

- Depressed Affect: Measures sad mood, crying, and feelings of loneliness, worthlessness, and fear.
- Somatic Complaints: Evaluates physical and behavioral symptoms such as poor appetite, restless sleep, and lack of energy.
- Positive Affect: Assesses the presence of positive feelings (e.g., happiness, hope, feeling just as good as others). These items are reverse-coded when calculating the total.
- Interpersonal Difficulties: Measures perceived social isolation and whether the respondent feels people are unfriendly or dislike them.

A bifactor analysis of the CES-D would seek to determine if it is feasible to score the general depression factor and, also, to score each subscale @fong_2016.

Bifactor methods are popular in many applied fields including psychopathology, personality, academic testing, intelligence and cognitive testing, health care outcomes, and in the fields of psychometrics and test development @bornovalova_2020@chen_2012@reise_2012. More relevant to our interest, studies have illustrated the utility of bifactor modeling for assessing school climate @galvez_2024, school engagement @stefansson_2016, adolescent risks and needs assessment @strand_2019, student psychological climate @frazier_2015 and child well-being @savahl_2023.

Finally, bifactor methods are not new --- they have been around for 80 years or so --- rather, they have been “rediscovered” and championed as a set of helpful tools to rethink and refine measurement scales @reise_2012. The fact that a bifactor analysis can be developed either using a confirmatory factor analysis (CFA) framework or an item response theory (IRT) framework adds to their flexibility and popularity @reise_2012@stucky_2015.

== Study Goal
<study-goal>
Our goal is to illustrate how a bifactor modeling approach can be helpful addressing an applied measurement problem. We will focus on three scales designed to be used in middle and high school needs assessment surveys and program evaluations. The scales measure the constructs of school connectedness, academic motivation, and academic press (aka academic expectations), all of which have been identified in the literature as indicators of a positive school climate @bates_2026.

The scales and items are listed as follows:

#strong[School Connectedness]

+ I feel close to people at my school
+ I am happy to be at my school
+ I feel like I am a part of my school
+ I feel safe at my school
+ In general, I am proud to be a student at my school

#strong[Academic Efficacy]

+ I have a positive attitude toward school
+ I am performing to the best of my ability in school
+ I feel I have made the most of my school experiences so far
+ I like the challenges of learning new things in school
+ I am confident in my ability to manage my school work
+ I feel my school experience is preparing me well for adulthood

#strong[Academic Press]

+ My school sets high standards for academic performance for all students
+ Students at my school respect others who get good grades
+ Students at school try hard to improve their school work
+ Students at school believe they can achieve the academic goals that have been set for them
+ My time at school is organized to help me do my best in my classes
+ Decisions at my school always focus on what is best for learning

The response scale for all items is #emph[Strongly disagree] (1), #emph[Disagree] (2), #emph[Can't decide] (3), #emph[Agree] (4), and #emph[Strongly agree] (5).

=== Research Questions
<research-questions>
In this example, we plan to rethink the traditional way these scales have been analyzed and scored. Using bifactor modeling techniques, we explore three questions/hypotheses about the scales that may have implications for alternative views of scale scoring and use in practice:

+ Is there a #strong[general factor] that runs across the scales? Because the scales are designed as measures of a school climate construct, our hypothesis is that there is a meaningful general factor underlying the scale set.
+ Can we re-think our concept of the #strong[reliability] of the scales? For example, does our assessment of scale reliability change when using #strong[model-based reliability coefficients] vs.~using the traditional #strong[coefficient alpha] that has been used historically?
+ Are there #strong[revised scoring implications] for the scales? More specifically, does #strong[bifactor model-based reliability] change how we approach the traditional scoring rules used for the scales?

== Load Packages and Data File
<load-packages-and-data-file-5>
For this analysis we use IRT bifactor methods as implemented in the #emph[mirt] package @chalmers_2012. In addition, we use the #emph[BifactorIndicesCalculator] @dueber_2025 package which is designed to compute the various bifactor indices we discuss below. We load the packages with the following commands:

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(mirt)");],
[#FunctionTok("library");#NormalTok("(BifactorIndicesCalculator)");],));
]
The data for our example came from 918 middle and high school students. We read the data file as follows:

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#StringTok("\"bifactor.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],));
]
== Analysis Strategy
<analysis-strategy>
We structure our analysis strategy following recommendations by #cite(<li_2025>, form: "prose"), #cite(<reise_2018>, form: "prose"), and #cite(<rodriguez_2016a>, form: "prose").

=== Model Fitting
<model-fitting>
As a first step in our analysis, we fit a #emph[one-factor model] to all items. This model is a 'baseline' that gives us a sense about how all the items load on a general factor and how well that model fits the data. Factor loading results from this model are also used in model comparisons and in bifactor indices calculations.

The second model we fit is a #emph[restricted bifactor model]. This model specifies that the covariance among a set of item responses can be accounted for by a single general factor that reflects the common variance running among all items and a set of group factor (sometimes referred to as specific factors) that reflect additional variance attributed to each group factor. It is assumed that the general factors and group factors are all orthogonal (uncorrelated). This orthogonality allows for a partitioning of variance that is necessary in the computation of bifactor indices discussed below.

Following suggestions of #cite(<maydeu_2015>, form: "prose"), we assess the overall fit of both models using two indices: root mean square error of approximation (RMSEA) and standardized root mean square residual (SRMR). The RMSEA is computed from the M2\* limited information fit statistic for ordinal data @cai_2013 (it is like a chi-square). RMSEA values ≤ .08 are generally taken to indicate adequate fit, while values ≤ .05 indicate a close model fit. The SRMR is a measure of the difference between actual correlations of items and model-implied correlations with smaller values indicating closer model-data fit. SRMR values ≤. .05 generally suggest an adequately fitted model.

=== Bifactor Indices
<bifactor-indices>
Once a plausible bifactor model has been fit, a number of important indices are available to assist in informing our research questions @reise_2012@rodriguez_2016a. We discuss them in some detail in the context of our research questions as follows:

#strong[Question 1. Is there a general factor that runs across the scales?]

#strong[Explained common variance (ECV):] The ECV index expresses the percent of common variance explained by the general factor in a bifactor model; it is a unidimensionality index that is directly related to the strength of the general factor.

The ECV equation is:

$ upright("ECV") = frac(sum_(i = 1)^p lambda_(i \, upright("general"))^2, sum_(i = 1)^p sum_(k = 1)^m lambda_(i \, k)^2) $

where the numerator represents the total common variance attributable to the general factor and the denominator represents both general factor common variance and common variance attributable to group factors (in our case the three subscales). Thus, the ECV is expressed as the proportion of common variance attributable to the general factor with higher values indicating a stronger general factor.

#strong[Percent of Uncontaminated Correlations (PUC):] The PUC index is used in conjunction with the ECV index to further assess dimensionality. The PUC measures the proportion of item-to-item correlations in a scale that are influenced by only one latent source (the general factor) without being "contaminated" by multidimensionality (group/specific factors). Higher values for the PUC indicate that a higher percentage of correlations are not contaminated by the correlations that measure both the general and group factors.

The PUC equation is:

$ P U C = 1 - frac(sum_(j = 1)^k frac(p_j \( p_j - 1 \), 2), frac(p \( p - 1 \), 2)) $ where $p$ is the total number of items in the scale, $p_j$ is the number of items that load on a specific group factor $j$, $k$ is the total number of group factors, $frac(p \( p - 1 \), 2)$ represents the total number of unique item correlations, and $frac(p_j \( p_j - 1 \), 2)$ represents the number of correlations confounded ("contaminated") by multidimensionality. Subtracting the right side value from 1 gives the proportion of uncontaminated correlations.

#strong[Average Relative Parameter Bias (APRB):] The APRB helps determine how much the estimated general item factor loadings are influenced by the inclusions of group factors in a bifactor model compared to a simpler unidimensional model. It is computed by taking the difference between an item's loading on the general factor in a bifactor model and the item's loading on the unidimensional model, then dividing that difference by the general factor loading. The APRB is that difference averaged over all items.

The ARPB equation is:

$ A R P B = 1 / k sum_(i = 1)^k lr(|frac(lambda_(i \( u n i \)) - lambda_(i \( g e n \)), lambda_(i \( g e n \)))|) $

where $lambda_(i \( u n i \))$ is the item's loading in the unidimensional model, $lambda_(i \( g e n \))$ is the general factor loading of that item in the bifactor model, and $k$ = total number of items.

#strong[\2. Can we re-think our concept of the reliability of the scales?]

Bifactor analysis @reise_2012 popularized model-based reliability by providing a framework to estimate the unique internal consistency of both the general factor and group factors simultaneously @reise_2013. #emph[OmegaH] and #emph[OmegaHS] are reliability indices.

=== OmegaH
<omegah>
Omega hierarchical measures the amount of variance in observed scores that is accounted for by the general factor after controlling for the variance explained by the group/specific factors. It also can be interpreted as the portion of true score variance solely due to the general construct. A value of 0.80, for instance, implies that 80% of the variance in the total scale score is accounted for by the general factor, and not the specific group factors or measurement error.

The following equation shows how $omega$-hierarchical is computed once a model has been fitted.

$ omega_H = frac(\( sum lambda_(g e n e r a l) \)^2, \( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(S C) \)^2 + sum lambda_(A E) \)^2 + sum lambda_(A P) \)^2 + sum \( 1 - h_i^2 \)) $ The components of the equation are defined as follows:

- The numerator term $\( sum lambda_(g e n e r a l) \)^2$ is the sum of the general factor loadings squared. It represents the general score variance explained as a function of the item factor loadings.

- The denominator term $\( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(S C) \)^2 + sum lambda_(A E) \)^2 + sum lambda_(A P) \)^2 + sum \( 1 - h_i^2 \)$ is the sum of the general factor loadings squared, group factor loadings squared, and the sum of the error (1 - communality).

=== OmegaHS
<omegahs>
Omega hierarchical subscale coefficients represent the proportion of subscale score variance attributable to a specific group factor, after removing variance explained by the general factor. It indicates if a subscore has enough unique, reliable variance to be useful beyond the total score.

The following equation shows how omega hierarchical subscale is computed once a model has been fitted.

$ omega_(H S) = frac(\( sum_(i = 1)^k lambda_(upright("group")) \)^2, \( sum_(i = 1)^k lambda_(g e n e r a l) \)^2 + \( lambda_(upright("group")) \)^2 + sum_(i = 1)^k sum \( 1 - h_i^2 \)) $

The components of the equation are defined as follows (note: this equation is for each group):

- The numerator term $\( sum_(i = 1)^k lambda_(\, upright("group")) \)^2$ is the sum of the group factor loadings squared. It represents the score variance for that group explained as a function of the item factor loadings.

- The denominator term $\( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(g r o u p) \)^2 + sum \( 1 - h_i^2 \)$ is the sum of the group factor loadings squared and the sum of the group error (1 - communality).

== The Analysis
<the-analysis-3>
The path diagram guiding our primary data analysis plan is shown in Figure 1. Individual measured items are listed in rectangles, whereas constructs (factors) are shown in ellipses. From a bifactor perspective, the important part of this illustration is that item responses are influenced by two sources ----- a general construct and a group construct to which an item belongs. For example, a student's response to Item Connect.1 (“I feel close to people at my school”) is influenced by both the general school climate construct and the group school connectedness construct as indicated by the two arrows coming into the School Connectedness (SC) Connect.1 rectangle.

#figure([
#box(image("bifactor_model.png", width: 75.0%))
], caption: figure.caption(
position: bottom, 
[
Figue 1. Path Diagram for the Bifactor Model
]), 
kind: "quarto-float-fig", 
supplement: "Figure", 
)


To test whether the items measure the group construct to which they were attached (e.g., academic motivation) as well as the general school climate construct, we examine and compare both a one-factor model (where each item loads on only one general factor) and a bifactor model (where each item loads on both the general factor and one group factor).

=== One-Factor Model
<one-factor-model>
We start our analysis by running a one-factor model using the following #emph[mirt] syntax:

#block[
#Skylighting(([#NormalTok("uni.mod ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("mirt");#NormalTok("(");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("                ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("                ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("                ");#AttributeTok("itemtype =");#NormalTok(" ");#StringTok("'graded'");#NormalTok(", ");],
[#NormalTok("                ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(")");],));
]
Next, we call for model fit indices:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#FunctionTok("M2");#NormalTok("(uni.mod, ");],
[#NormalTok("   ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"M2*\"");#NormalTok(", ");],
[#NormalTok("   ");#AttributeTok("QMC =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("       M2 df p RMSEA RMSEA_5 RMSEA_95 SRMSR   TLI   CFI");],
[#NormalTok("stats 293 68 0  0.06   0.053    0.067 0.104 0.911 0.929");],));
]
]
Our obtained coefficients of RMSEA = .060 and SRMSR = .104 present a mixed picture about this model. Although the RMSEA value is well within acceptable cutoff boundaries, the SRMSR value does not meet a recommended cutoff. However, technically a model is not acceptable if any major fit index falls outside the recommended range. Despite the fact that this is not a good fitting moel, it is important in the next few steps.

=== Bifactor Model
<bifactor-model>
The following #emph[mirt] syntax runs a bifactor model:

#block[
#Skylighting(([#NormalTok("specific ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#DecValTok("1");#NormalTok(",");#DecValTok("1");#NormalTok(",");#DecValTok("1");#NormalTok(",");#DecValTok("1");#NormalTok(",");#DecValTok("1");#NormalTok(",");],
[#NormalTok("              ");#DecValTok("2");#NormalTok(",");#DecValTok("2");#NormalTok(",");#DecValTok("2");#NormalTok(",");#DecValTok("2");#NormalTok(",");#DecValTok("2");#NormalTok(",");#DecValTok("2");#NormalTok(",");],
[#NormalTok("              ");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(",");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bi.mod ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bfactor");#NormalTok("(");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("                  ");#AttributeTok("model =");#NormalTok(" specific, ");],
[#NormalTok("                  ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("itemtype =");#NormalTok(" ");#StringTok("'graded'");#NormalTok(", ");],
[#NormalTok("                  ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
We call for our bifactor model fit indices:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],
[#FunctionTok("M2");#NormalTok("(bi.mod, ");],
[#NormalTok("   ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"M2*\"");#NormalTok(", ");],
[#NormalTok("   ");#AttributeTok("QMC =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("       M2 df p RMSEA RMSEA_5 RMSEA_95 SRMSR   TLI  CFI");],
[#NormalTok("stats 114 51 0 0.037   0.028    0.046 0.051 0.967 0.98");],));
]
]
Our obtained coefficients of RMSEA = .037 and SRMSR = .051 both suggest that this is an acceptably fitting model.

=== List and Compare One Factor and BiFactor Standardized Loadings
<list-and-compare-one-factor-and-bifactor-standardized-loadings>
In the next step in the process, one-factor and bifactor model comparisons can be substantively informed by an examination of factor loadings @li_2025. Loadings provide granular insights into factor-item relations.

==== A Quick Aside on Variance Partitionng and Factor Orthogonality
<a-quick-aside-on-variance-partitionng-and-factor-orthogonality>
Before we start an examination of loadings, however, we should present a brief discussion about variance partitioning. This is a strength of bifactor modeling and is a product of the orthogonality of factors in a bifactor model. Orthogonality is the assumption that the general factor and the group factors are completely uncorrelated (statistically independent). This restriction allows the model to clearly separate and quantify how much unique variance in an item is driven by the general factor versus the item's group factor.

We illustrate this at the item level. For a standardized item $i$, its total variance can be partitioned as follows:

+ #emph[General Factor Variance:] The proportion of variance explained by the overarching, construct-wide factor. This is calculated as the square of the standardized loading on the general factor ($lambda_(g e n e r a l)^2$).
+ #emph[Specific Factor Variance:] The proportion of variance uniquely captured by the group (or subscale) to which the item belongs, controlling for the general factor. This is calculated as the square of the standardized loading on the group factor ($lambda_(g r o u p)^2$).
+ #emph[Measurement Error:] The remaining variance not accounted for by any of the latent factors. This represents unreliability and unique item variance, calculated as $1 - \( lambda_(g e n e r a l)^2 + lambda_(g r o u p)^2 \)$.

The formula for the total variance of an item as a sum of constituent parts is:

\$\$
\\small \\text{Total Variance} = \\lambda\_{general}^2 + \\lambda\_{group}^2 + 
(1 - \\lambda\_{general}^2 + \\lambda\_{group}^2) = 1.0
\$\$

To find out exactly what proportion of an item's variance comes from the general factor, its associated group factor, and error, the above formula, when applied to the item Connect.1, is instructive (see factor loading output below):

\$\$
\\small \\text{Connect.1 Total Variance} = .629^2 + .435^2 + .415 = 1.0
\$\$ Following through with the math, you get:

\$\$
\\small \\text{Connect.1 Total Variance} = .396 + .189 + .415 = 1.0
\$\$ where .396 is the variance accounted for by the general factor, .189 is the variance accounted for by the group factor, and .415 is the remaining or error variance.

==== Factor Loadings
<factor-loadings>
Factor loading estimates for the both models are shown below.

#block[
#Skylighting(([#NormalTok("combined_loadings ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("round");#NormalTok("(combined_loadings, ");#DecValTok("3");#NormalTok(")");],
[#FunctionTok("print");#NormalTok("(combined_loadings, ");#AttributeTok("zero.print =");#NormalTok(" ");#StringTok("\".\"");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("           One-Factor General Connectedness Efficacy Press");],
[#NormalTok("Connect.1       0.721   0.629         0.435        .     .");],
[#NormalTok("Connect.2       0.853   0.754         0.569        .     .");],
[#NormalTok("Connect.3       0.808   0.717         0.450        .     .");],
[#NormalTok("Connect.4       0.673   0.606         0.310        .     .");],
[#NormalTok("Connect.5       0.860   0.790         0.446        .     .");],
[#NormalTok("Efficacy.1      0.657   0.632             .    0.424     .");],
[#NormalTok("Efficacy.2      0.542   0.514             .    0.591     .");],
[#NormalTok("Efficacy.3      0.635   0.598             .    0.416     .");],
[#NormalTok("Efficacy.4      0.549   0.521             .    0.485     .");],
[#NormalTok("Efficacy.5      0.542   0.498             .    0.641     .");],
[#NormalTok("Efficacy.6      0.786   0.818             .    0.135     .");],
[#NormalTok("Press.1         0.694   0.669             .        . 0.367");],
[#NormalTok("Press.2         0.615   0.524             .        . 0.509");],
[#NormalTok("Press.3         0.679   0.554             .        . 0.724");],
[#NormalTok("Press.4         0.692   0.573             .        . 0.662");],
[#NormalTok("Press.5         0.747   0.744             .        . 0.246");],
[#NormalTok("Press.6         0.732   0.720             .        . 0.355");],));
]
]
Focusing first on the "One-factor" coefficients and using a cutoff of $gt.eq$ .50 @li_2025, all items had a substantive relationship with the school climate construct. The item with the lowest loading (.542) was Efficacy.2 (“I am performing to the best of my ability in school”) and the item with the highest loading (.860) was Connect.5 (“In general, I am proud to be a student at my school”). All-in-all, despite the fact that the one-factor model was not a good fitting model, item factor loadings were acceptable.

Turning to the "General" bifactor loadings, a similar picture obtains. Although the loadings were slightly smaller compared to the One-factor loadings, all but one for item Efficacy.5 (= .498) was $lt.eq$ .50. The largest general factor loading = .818) was for item Efficacy.6 ("I feel my school experience is preparing me for adulthood").

Next, after controlling for the general factor, the loadings on group factors were generally quite good (using a recommended minimal loading cutoff of $gt.eq$ .30). Keep in mind that these loadings represent residual variance, that is, variance shared after general factor variance has been accounted for. It is generally expected that group factors will smaller than general factor loadings, although in our case there are some exceptions (Efficacy.5, for example, has a general factor loading =.498 and a group factor loading = .641; Press.4 and Press.5 show a similar pattern). These high factor loadings indicate that the group constructs are plausible even after the effects of the general factor have been partialled out. There is one loading pattern that is an exception. Although the item Efficacy.6 group loading (=.135) is small, its loading on the general factor is the largest General factor loading (again = .818). This means that most of the variance accounted for in item Efficacy.6 can be attributed to the general factor and very little can be attributed to the group factor.

After examining our factor loadings, our conclusion is that using a cutoff of .50, all items had a substantive relationship with the school climate construct (as indicated by both the One-factor and General factor loadings). Also, using a cutoff of \> .30, loadings on the group factors were acceptable for school connectedness, for motivation (except for Efficacy.6 as we discussed above), and for academic press (except for Press.5).

=== Examine Bifactor Indices
<examine-bifactor-indices>
Finally, we examine important bifactor indices that will help us answer our research questions.

==== Model level Indices
<model-level-indices>
Our first research question is:

+ Is there a #strong[general factor] that runs across the scales?

The three indices that help us answer the first question are ECV.G (explained common variance for the general factor), PUC (percent of uncontaminated correlations), and OmgeaH.G (OmegaH for the general factor). We use the following recommended cutoffs @reise_2013 to decide if the scale items are essentially unidimensional (the indices and their computational formulas are discussed above). These authors suggest that when the PUC is lower than .80, an ECV value \> .60 and an OmegaH value \> .70 can serve as cutoffs to decide if the general factor in a bifactor model can be treated as essentially unidimensional. Also, an ARPB index \< .10 can be factored into our dimensionality determination. Recall that the APRB is a measure of the average difference between general factor loadings and unidimensional factor loadings; it quantifies how much the loadings are biased if we ignore the group factors.

Model level output from the #emph[bifactorIndices] package are:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits=");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bi.indices");#SpecialCharTok("$");#NormalTok("ModelLevelIndices ");],));
#block[
#Skylighting(([#NormalTok("   ECV.G      PUC  Omega.G OmegaH.G     ARPB ");],
[#NormalTok("  0.6446   0.7059   0.9586   0.8177   0.0944 ");],));
]
]
The obtained values:

- ECV.G = .645 indicates that the general factor explains 65% of the common variance
- PUC = .706 indicates that 71 percent of the item correlations are uncontaminated by measuring both general and group factors
- OmegaH = .818 indicates that 82 percent of the variance in the total score is true score variance (attributable to the general latent variable)
- ARPB = .094 falls in the range of acceptable bias.

Taken together and using recommended cutoff noted above, our obtained model level indices support the argument that our three scales measure a general factor in common (that it is unidimensional).

==== Factor Level Indices
<factor-level-indices>
Our second research question is:

#block[
#set enum(numbering: "1.", start: 2)
+ Can we re-think our concept of the #strong[reliability] of the scales? Does our view of scale reliability change when using model-based coefficients?
]

We start the discussion of this question by reporting coefficient alpha ($alpha$) for each scale. Alpha is a traditional measure of internal consistency reliability and is the method used most often in applied uses of the scales.

- School Connectedness: $alpha$ = .870
- Academic Efficacy: $alpha$ = .823
- Academic Press: $alpha$ = .861

Recall that $alpha$ is an index indicating how well a group of questions measures a single, overall concept. It can be interpreted as representing the proportion of variance in a scale that is attributable to true underlying differences between respondents, rather than random measurement error.

For example, the obtained $alpha$ = .87 for the school connectedness scale can be interpreted as indicating that 87% of the differences in student scores reflect actual differences in their true scores. The remaining 13% is due to random noise (e.g., guessing, fatigue, or poorly worded questions. Similarly, the obtained $alpha$ = .82 for academic efficacy can be interpreted as indicating that 82% of the true score variance reflects student differences, whereas 18% is measurement error. Finally, the obtained $alpha$ = .86 for academic press can be interpreted as indicating that 86% of the true score variance reflects student differences, whereas 14% is measurement error. Using a cutoff of .70 as representing an acceptable level of reliability, we conclude that items for each scale are internally consistent.

We now turn our attention to the model-based reliability indices shown in the following output. To answer question 2, we focus on the OmegaH column using the following guide for rows: G is $omega_H$ for the general factor; S1 is $omega_(H S)$ for the school connectedness scale; S2 $omega_(H S)$ for the academic efficacy scale; and S3 is $omega_(H S)$ for the academic press scale.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bi.indices");#SpecialCharTok("$");#NormalTok("FactorLevelIndices");],));
#block[
#Skylighting(([#NormalTok("   ECV_SS ECV_SG ECV_GS Omega OmegaH     H    FD");],
[#NormalTok("G   0.645 0.6446  0.645 0.959  0.818 0.933 0.936");],
[#NormalTok("S1  0.290 0.0916  0.710 0.918  0.262 0.569 0.806");],
[#NormalTok("S2  0.382 0.1238  0.618 0.892  0.322 0.665 0.828");],
[#NormalTok("S3  0.388 0.1399  0.612 0.917  0.334 0.722 0.878");],));
]
]
When interpreting these indices, keep in mind that they are a product of the orthogonality of the scales. Thus,

- #emph[$omega_H$] represents the proportion of variance in the total score that is attributable to the general factor alone.
- Each #emph[$omega_(H S)$] represents the proportion of variance in a specific subscale score attributed solely to the targeted group factor, after controlling for the general factor.

Starting first with #emph[$omega_H$], recall that it measures the amount of true score variance in observed scores that is accounted for by the general factor after controlling for the variance explained by the group/specific factors. Our obtained value of .818 indicates that 82% of the variance in the total scale score is accounted for by the general factor, and not the specific group factors or measurement error. Another way of interpreting our finding is to say that our $omega_H$ index indicates that 82% of the reliable variance in the total score is due specifically to the general school climate factor, independent of the variance contributed by the specific subscale factors. This is a higher-is-better index where a recommended cutoff of $gt.eq$ .80 indicates that the general factor is a reliable factor (we discussed this above in Question 1).

Next we examine each of the $omega_(H S)$ coefficients for the group factors. These coefficients are residualized --- each represents the proportion of reliable variance in the group score after the general factor variance has been partialed out. Because they are based on residuals, $omega_(H S)$ values tend to be smaller and thus cutoff recommendations tend to be smaller. For example, a cutoff of $gt.eq$ .30 indicates that the group factor explains a meaningful amount of unique reliable variance and can be considered to have "added value", whereas a value between .20 - .30 suggests that a group factor provides some localized information, but should be interpreted with caution, usually in conjunction with the general factor @smits_2015. We need to add here that recommendations in the literature about subscale cutoffs is quite variable and appears to depend on the type of (or purpose for) use. Our cutoffs are at the low end of the recommendation spectrum.

Two of our group factors have a value of $omega_(H S)$ \> .30 --- Academic Efficacy ( = .322) and Academic Press (= .334). This suggests that these scales have meaning over and above the general school climate construct. The coefficient for School Connectedness (= .262) falls into the "interpret with caution" category. All-in-all, these are positive findings. In many bifactor applications, $omega_(H S)$ \< .20 values are common, which can create interpretation challenges.

In addition, the coefficients in the Omega column of the above table are are model-based equivalents of coefficient alpha. Like alpha, they are "composite" reliability indices where composite means they measure the overall reliability of a set of items rather than the reliability of a single item.

The coefficients for each scale are:

- School Connectedness: $alpha$ = .870; $omega$ = .910;
- Academic Efficacy: $alpha$ = .823; $omega$ = .892)
- Academic Press: $alpha$ = .861; $omega$ = .917

You will note that the coefficients are 'in the same ballpark'. The key difference between them is due to how they are computed. Alpha uses item and scale variances in its computation. Omega is based on a factor analytic approach, and uses factor loadings to estimate the variance components needed to estimate reliability. The general consensus is that because it is model-based, Omega provides a more accurate, robust, and realistic estimate.

Finally, the answer to question 2 --- Can we re-think our concept of the reliability of our scales? --- is relatively straight-forward. If we focus on coefficient alpha (or Omega, for that matter), our conclusion is that because each of the reliability coefficients exceed a $gt.eq$ .70 cutoff, the individual scales can be considered as reliable. However, that picture changes if we look at reliability in the bifactor context. What we discover is that we have strong general factor that accounts for 82% of the observed total score variance that is true score variance. It is a reliable general factor. Once the true score variance attributed to the general factor is accounted for, individual group true score reliability is attenuated. We see that in the smaller $omega_(H S)$ coefficients.

==== Item Level Indices
<item-level-indices>
Finally, we use an an index --- item-level explained common variance (I-ECV) --- to identify items that are predominantly influenced by the general factor with little group factor influence @stucky_2015. Specifically, the I-ECV measures the proportion of an item's common variance explained by the general factor, relative to its group factor.

The formula for the I-ECV is:

$ upright("I-ECV")_j = frac(lambda_(G j)^2, lambda_(G j)^2 + sum_(s = 1)^m lambda_(s j)^2) $

where the numerator $lambda_(G j)^2$ is the item factor loading on the general factor squared, and the denominator \$#emph[{Gj}^{2} + ]{s=1}#super[{m}\_{sj}]{2} and $lambda_(G j)^2 + sum_(s = 1)^m lambda_(s j)^2$ is the item factor loading on the general factor plus the sum of squared factor loadings for the other items in the group.

The I-ECV has a couple of uses. First, it flags items that appear to predominantly measure the general factor, but do not appear to be a measure of their group factor in any substantive way. Second, results from the I-ECV analysis can inform the construction of a shorter scale that can be used as a proxy for the full scale @stucky_2015.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bi.indices");#SpecialCharTok("$");#NormalTok("ItemLevelIndices");],));
#block[
#Skylighting(([#NormalTok("            IECV RelParBias");],
[#NormalTok("Connect.1  0.677    0.14617");],
[#NormalTok("Connect.2  0.637    0.13245");],
[#NormalTok("Connect.3  0.717    0.12763");],
[#NormalTok("Connect.4  0.793    0.11049");],
[#NormalTok("Connect.5  0.759    0.08845");],
[#NormalTok("Efficacy.1 0.690    0.04039");],
[#NormalTok("Efficacy.2 0.430    0.05420");],
[#NormalTok("Efficacy.3 0.675    0.06116");],
[#NormalTok("Efficacy.4 0.536    0.05420");],
[#NormalTok("Efficacy.5 0.377    0.08856");],
[#NormalTok("Efficacy.6 0.974    0.03811");],
[#NormalTok("Press.1    0.768    0.03770");],
[#NormalTok("Press.2    0.515    0.17346");],
[#NormalTok("Press.3    0.370    0.22460");],
[#NormalTok("Press.4    0.429    0.20744");],
[#NormalTok("Press.5    0.902    0.00441");],
[#NormalTok("Press.6    0.804    0.01608");],));
]
]
Using a recommended cutoff value of .85 @stucky_2015, two items have non-trivial I-ECV values: Efficacy.6 (= .974) and Press.5 (= .902). We saw evidence of these high I-EVC values in the group factor loadings for each item where Efficacy.6 = .135 and Press.5 = .246. Because of the dominance of the variance accounted for by the general factor in these items, they should probably be excluded from group scale scores.

A second helpful item level index is the item relative parameter bias (I-RPB). The I-RPB compares an item's loading on the general factor to its loading on the unidimensional model.

The formula for the I-RPB is:

$ upright("I-RPB") = frac(lambda_(u n i) - lambda_(g e n), lambda_(g e n)) $ Where $lambda_(u n i)$ is the standardized factor loading in the unidimensional solution, and $lambda_(g e n)$ is the general factor loading in the bifactor solution. The I-RPB tells you the exact distortion for a specific item; if an item's loading changes significantly when going from the bifactor model to the unidimensional model it has high bias.

We can see the relationship between unidimensional and general factor loadings and the I-RPB. The loadings for Press.5 for the unidimensional model is .747 and is .744 on the general factor. Using the above equation, the I-RPB for this item is a very small .004. The difference between the Press.3 unidimensional loading of .692 and the general factor loading of .554 is quite large, resulting in a high I-RPB of .225. The suggested cutoff for an acceptable I-RPB is ≤ .15, which implies that the differences between loadings is slight meaning that the item can be safely used in a total, unidimensional score. A score \> .15 indicates that the multidimensionality implied by the bifactor model is too strong to ignore and forcing the item into a unidimensional score distorts the item's true meaning. Items Press.2, Press.3, and Press.4 exceed the cutoff. Because the item's variance is significantly tied to the specific subscale, researchers are justified in scoring and interpreting that subscale independently. If multiple items in the same domain display I-RPB values (\> .15), it indicates the subscale provides unique, actionable information that is clinically or practically meaningful, independent of the general factor.

Lastly, our question 3 is:

#block[
#set enum(numbering: "1.", start: 3)
+ Are there #strong[revised scoring implications] for the scales?
]

Ultimately, our interest in these scales is in the student scores they produce. We use these scores for a number of purposes: (1) in developing school-wide programs that address school climate (as measured by school connectedness, academic efficacy, and academic press, (2) in evaluating those programs using structured evaluation designs, and (3) in some instances, flagging students who might be in need of individualized attention for, say, problems with academic efficacy, and using that scale to track outcome progress over time.

Historically, the scales have been scored as sum scores (or mean scores) using coefficient alpha as a justification for that scoring strategy. There has not been consideration given to the fact that the individual scales might measure a larger construct that also might be helpful in applied settings --- evaluating a program designed to improve school-wide climate, for example.

Based on our bifactor results, we make the following recommendations about scoring these scales:

- #strong[School climate:] We recommend that scale users compute a composite score for all items. Results indicate that the general factor is a strong factor and that, despite the multidimensionality in the data, a total composite score is viable.
- #strong[School Connectedness:] We noted above that the $omega_(H S)$ = .262 puts it in the category "interpret with caution" category. However, we still think this scale has added value and could be used for specific planning and/or evaluation tasks in a school setting.
- #strong[Academic Efficacy:] A composite score for this scale is acceptable. One consideration has to do with the Efficacy.6 item. It has a low loading on the efficacy factor and a high loading on the general factor. Also, consistent with this loading pattern, the I-ECV a very high with nearly 97% of the variance in this item explained by the general factor. As we noted above, this item should probably be excluded from the scale's scoring.
- #strong[Academic Press:] A composite score for this scale is acceptable. Again, consideration needs to be given to including Press.5 item. It has a low loading on the press factor and a high loading on the general factor. Also, the I-ECV is high with just over 90% of the variance in the item explained by the general factor. This item should probably be excluded from the scale's scoring.

== Conclusions
<conclusions-2>
We hope this vignette provides an accessible example of how using bifactor modeling in assessing scales designed for use in school settings has benefits. Taking a broader view, we think bifactor methods are potentially highly useful to social work measurement researchers, primarily because it allows them to simultaneously measure a broad, underlying concept (like school climate) while capturing the unique variance of specific dimensions (like school connectedness, academic efficacy, or academic press).

Some key benefit of bifactor modeling social work measurement include:

- #strong[Clarifying Dimensionality:] Many social work scales (e.g., life satisfaction, trauma symptoms, and social functioning) measure complex, multifaceted behaviors. A bifactor model explicitly tells a researcher whether a scale is better represented by one single composite score or by multiple, distinct subscale scores.
- #strong[Isolating General vs.~Specific Effects:] Researchers can determine how much of a client's response is driven by the general construct versus a specific subscale. In practical use, this distinction is critical for evaluating whether a targeted interventions impacts the broad condition or only specific areas.
- #strong[Improving Precision:] By parsing out general variance, researchers can see whether specific subscales provide any useful information beyond the general construct. If the general factor accounts for most of the variance, it guides the practitioner to rely on the total score rather than over-interpreting minor subscale differences.
- #strong[Handling Multidimensionality:] Social work instruments can be inadvertently multidimensional due to factors like varying item wording (e.g., positively vs.~negatively framed statements). Bifactor modeling can account for this nuisance variance safely, preventing the incorrect assumption that an instrument is strictly unidimensional.

== References
<references-8>
= Reliability
<reliability>
== Measurement Reliability in Social Work and Other Applied Professions
<measurement-reliability-in-social-work-and-other-applied-professions>
Practitioners regularly use scales to inform decisions they make about clients and programs. Making a decision about the level of depression or anxiety a client is experiencing could require the use of a diagnostic or screening scale (the PHQ-9 or GAD-7, for example). In a larger context, a school social worker responsible for school-wide prevention programming could use the results of a needs assessment to design interventions. Such an assessment would require collecting student data using carefully designed scales dealing with diverse areas of potential need (e.g., school climate, bullying, safety). The list of possible use for measurement scales in practice is endless --- practitioners use them everyday in the real world. Some impacts of measurement reliability in practice include:

- #strong[Accurate Decision-Making:] Reliable tools can ensure that data gathered regarding client needs, strengths, and barriers are consistent over time and settings. Unreliable tools and scales cloud the accuracy of clinical or practice decision-making.

- #strong[Effective Monitoring and Evaluation:] Reliable measurements allow practitioners to track client progress accurately. If an instrument is unreliable, changes in client scores might reflect a faulty tool rather than real improvements in a client's outcome.

- #strong[Confidence in Outcomes:] The first two impacts lead to this --- if we use reliable instruments to guide our practice decision-making and use reliable tools to track and monitor client outcomes, we increase our confidence that our assessment of those client outcomes is accurate and consistent.

== Reliability in the Context of Argument-based Validity
<reliability-in-the-context-of-argument-based-validity>
Further, given the importance of the decisions that practitioners make in their daily practice, we take the position here that any measurement tool supporting a decision should be the product of an argument-based validity assessment process. Argument-based validity in measurement research focuses on building a logical case --- a validity argument --- to justify the interpretation and use of scores @bowen_2008. The basic principles of argument-based validity are elaborated in the most recent #emph[Standards for Educational and Psychological Testing] @standards_2014. (see the Introduction chapter for a discussion of argument based validation).

Scale or test reliability is truly a cornerstone of argument-based validity. Reliability assesses the consistency, stability, and precision of measurements, all of which are necessary prerequisites for drawing valid inferences. In argument-based validity, reliability provides the foundational evidence needed to support the claim that a test or scale measures a construct accurately across different times, settings, raters, or respondents. The following quote captures the importance of reliability to a validity argument:

#quote(block: true)[
"… It should be recognized that the level of reliability of scores has implications for validity. Reliability of data bears on the generalizability or dependability of the scores and/or the consistency of classifications of individuals derived from the scores. To the extent that scores are not consistent across replications of the testing procedure (i.e., to the extent that they reflect random errors of measurement), their potential for accurate prediction of criteria, for beneficial examinee diagnosis, and for wise decision making is limited" @standards_2014[p.34-35].
]

== Goal of the Vignette
<goal-of-the-vignette>
In this vignette, our focus is on two measures of #strong[internal consistency reliability] --- coefficient alpha and the family of model-based omega coefficients. Internal consistency reliability measures how well different items on a test, survey, or scale relate to each other and measure the same underlying construct. It is the degree to which multiple items within a test or survey --- all designed to measure the same underlying trait, skill, or concept --- produce similar results. It checks whether the individual parts of a measurement tool are cohesive and consistently pulling in the same direction.

== Coefficient Alpha
<coefficient-alpha>
Coefficient alpha is extremely popular and widely used in the social sciences @raykov_2019. It is probably the coefficient you are most used to seeing in a measurement research article. Alpha has its roots in the Classical Test Theory (CTT) measurement framework @devellis_2006@allen_yen_2002. It is derived from the key components of CTT which state that an observed score (O) for a respondent or test-taker is the sum of a true score (T) and measurement error (E). $ O = T + E $ This equation, when expressed in variance terms, defines reliability as the proportion of total variance in an observed score (which is typically a composite score or a sum score) that is attributed to true score variance:

$ upright("Reliability") \( R_(x x) \) = upright("True Score Variance") / upright("Observed Score Variance") = sigma_T^2 / sigma_O^2 $

One problem with the above equation is that a true score, and therefore true score variance, is latent. This creates a challenge in the estimation of internal consistency reliability based on the CTT model. The coefficient alpha equation shown below deals with the unknown true score variance by utilizing observed item variances and total test variance to calculate the ratio of true score variance to total variance @allen_yen_2002. The classic equation for coefficient alpha reliability is:

$ alpha = frac(k, k - 1) (1 - frac(sum_(i = 1)^k sigma_(y_i)^2, sigma_x^2)) $

The following are the key elements in this equation:

- The term $sigma_x^2$ is the variance of the total composite score. It contains both #emph[true score variance] and #emph[error variance].

- The term $sum_(i = 1)^k sigma_(y_i)^2$ is the sum of the variances of each item. This represents the unshared or unique variance for items.

- The term $frac(sum_(i = 1)^k sigma_(y_i)^2, sigma_x^2)$ is the variance ratio. It compares the sum of individual item variability to total test variability. Subtracting this term from 1 yields the proportion of variance explained by the covariances between items. If items do not correlate at all, $sigma_x^2$ = $sigma_(y_i)^2$ the ratio becomes 1, and $alpha$ becomes 0.

- Finally, the term $frac(k, k - 1)$ is a correction for the number of items. Because a sample variance is a biased estimator of the population variance, this term adjusts the estimate upwards. It also accounts for the fact that as you add more items to a test, the reliability tends to increase, even if the average correlation between items remains the same.

In summary, coefficient alpha is interpreted as a measure of the internal consistency or reliability of a set of scale items, indicating how closely related the set of items is as a group. It estimates the degree to which items measure the same underlying construct, with higher values (closer to 1.0) indicating higher internal consistency. Various threshold values have been put for use in interpreting the adequacy of the reliability of a scale based alpha with \>= .70 being the most commonly cited value @nunnally_1994@lance_2006[ for an interesting discussion about alpha cutoffs].

=== Key Assumptions
<key-assumptions>
Accurate estimation of coefficient alpha relies on meeting two assumptions: unidimensionality and tau-equivalence. Unidimensionality refers to the assertion that a set of items measure a single underlying construct. Stated differently, unidimensionality assumes the one, and only one, factor accounts for the correlations between items. Tau-equivalence assumes all items measure the same underlying construct equally well. It also assumes that measurement errors are uncorrelated with each other and with the latent variable. In factor analysis terms, tau-equivalence is reflected in equal factor loadings or, stated differently,it assumes that all items on a scale measure the underlying construct with equal precision.

Violating unidimensionality is generally considered worse for coefficient alpha than violating tau-equivalence. Violations of tau-equivalence typically cause minor negative bias (underestimation) of alpha, whereas violations of unidimensionality (multidimensionality) lead to serious, ambiguous interpretations of what the coefficient actually represents.

=== Summary Comments about Coefficient Alpha
<summary-comments-about-coefficient-alpha>
Despite its popularity, coefficient alpha has had its critics @mcneish_2018@sijtsma_2009@hoekstra_2019. Key criticisms and limitations of coefficient alpha include:

- #strong[Does Not Measure unidimensionality:] A high alpha value does not guarantee that a scale measures only one latent construct. A scale with multiple dimensions can still produce a high alpha.
- #strong[Over-sensitive to Test Length:] Coefficient alpha increases with the number of items, meaning very long, redundant tests can appear highly reliable, even if they possess low-quality items.
- #strong[Violations of Tau-Equivalence:] If items do not measure the construct with equal precision (i.e., tau-equivalence does not hold), alpha will likely underestimate the true reliability. This is a common problem in using alpha.
- #strong[Ignores Correlated Errors:] If items share common variance due to factors other than the main construct (e.g., similar phrasing), alpha can misrepresent the scale's true reliability.
- #strong[Sample Sensitivity:] Coefficient alpha depends on the variance of the sample in its computation; a homogeneous group (low variance) will result in a lower than a heterogeneous group.

Finally, notwithstanding its critics, coefficient has been a mainstay in reliability reporting for the past half-century (or more) @hayes_2020 and does not appear to be going away @savalei_2019. The following attributes account, in part, for its popularity and persistence:

- #strong[Simplicity:] It is easy to calculate and requires only one test or scale administration.
- #strong[Accessibility:] All major statistical packages include alpha in their reliability options.
- #strong[Historical Dominance:] Coefficient alpha was popularized by Cronbach around 1951, and since that time it became the standard measure for reliability in many fields (e.g., psychology, education, public health, social work. etc.). It is the most commonly reported reliability statistic @cho_2015@raykov_2019.
- #strong[Durabilty:] Despite criticisms, coefficient alpha has been durable, weathering the criticisms and persisting in popularity @raykov_2019.

== Model-based Reliability - The Omega Family
<model-based-reliability---the-omega-family>
Model-based reliability (specifically coefficient omega @mcdonald_1999) emerged, at least in part, as a direct methodological response to the strict, often unrealistic assumptions of tau-equivalence required by coefficient alpha @hayes_2020@green_2009@watkins_2017. Although alpha assumes that all items in a scale are essentially tau-equivalent (i.e., they measure the construct on the same scale, meaning all factor loadings are equal), real-world data often violate this, leading to violations of item uniformity and underestimation of reliability.

Model-based reliability refers to an estimation process that explicitly models the underlying structure of measurement data using a latent variable modeling technique such as confirmatory factor analysis or item response theory @reise_2012. Factor loading from these models are then used to compute various omega reliability coefficients (discussed below). This approach to reliability stands in contrast to the alpha estimation approach using item correlations or item and total scale variances @revelle_2019.

As we note above, a strength of omega coefficients is that they do not require that a tau-equivalence assumption be met. Factor loadings can be variable (this is referred to as #emph[congeneric] where items can measure the same construct but they do not necessarily do so with the same precision). However, the assumption of the unidimesionality and homogeneity of items is still required for omega coefficients. As is the case in estimating coefficient alpha, estimating omega using multidimensional data makes interpretation difficult.

=== McDonald's Omega
<mcdonalds-omega>
The following equation is for the McDonald's omega coefficient. It is used to assess the reliability of a single scale. Coefficient omega can be defined as a factor analytic "model-based" estimate of the proportion of variance in the unit-weighted total score (true score) attributable to all sources of common variance @rodriguez_2016a. It is a model-based alternative to coefficient alpha @reise_2018.

The equation for coefficient omega is:

$ omega = frac(\( sum_(i = 1)^k lambda_i \)^2, \( sum_(i = 1)^k lambda_i \)^2 + sum \( 1 - h_i^2 \)) $

The components of the equation are defined as follows:

- The numerator term $\( sum_(i = 1)^k lambda_i \)^2$ is the sum of item factor loadings squared. It represents the total score variance explained by the common factor as a function of the item factor loadings. This can also be referred to as #emph[true score variance].

- The denominator term $\( sum_(i = 1)^k lambda_i \)^2 + sum \( 1 - h_i^2 \)$ is the sum of the item factor loadings plus the sum of errors (1 - communality). It represents the #emph[total variance] of the observed scores (it is the sum of true score variance and total error variance).

This ratio of #emph[true score variance] explained by the common factor to #emph[total variance] is the omega reliability coefficient for the scale. It can be interpreted, for example, as follows: $omega$ = .85 means that 85% of the total composite score is estimated to be true score variance, while the remaining 15% is due to measurement error.

== Thoughts about Alpha and Omega
<thoughts-about-alpha-and-omega>
Key Differences:

- #strong[Assumptions:] Alpha assumes all items in a scale measure the same construct (unidimensional) and contribute equally (tau-equivalent) to the estimate. Violations of these assumptions can cause problems in the interpretation of alpha (i.e., alpha represents a lower bound of reliability when tau-equivalence is violated). Omega does not require the assumption of tau-equivalence (items can be congeneric) but it does require that the scale items measure the same construct.
- #strong[Accuracy:] If the tau-equivalence assumption is are met, alpha and omega are identical. However, if those assumptions are violated (common in social work), omega is a more robust measure of internal consistency reliability.
- #strong[Calculation Method:] Alpha is based on item and scale variance (or inter-item correlations), while omega is calculated using factor loadings from a Confirmatory Factor Analysis (CFA).
- #strong[Use Cases:] Omega is generally preferred as it is less likely to produce a biased reliability estimate than alpha. However, if an analysis of assumptions indicates that tau-equivalence and unidimensionality assumptions are met, either alpha or omega can be used @savalei_2019.
- #strong[Reliability to model; Model to reliability:] In calculating alpha or omega, the analysis flow is, to some extent, reversed. Alpha typically is assessed before model fitting using item and scale variances its computation. Omega, on the other hand, is assessed after a model has been fitted and it is computed using factor loadings from the fitted model as described above.

== Which to Use?
<which-to-use>
Many recent researchers strongly recommend using McDonald's omega over Cronbach's alpha @hayes_2020@flora_2020@watkins_2017@mcneish_2018@revelle_2019. However, it is important to note that sometimes the difference between them is negligible, so the choice may not affect the results as much as some researchers and practitioners believe (see #cite(<savalei_2019>, form: "prose") for an extended discussion about some key consideration in using alpha and omega). In fact, if the assumptions of tau-equivalence and unidimensionality hold for a scale, alpha and omega are equivalent@flora_2020.

== Bifactor Model Reliability
<bifactor-model-reliability>
Bifactor analysis @reise_2012 popularized model-based reliability by providing a superior framework to estimate the unique internal consistency of both a general, overarching factor and specific sub-scale factors simultaneously @reise_2013. By allowing all items to load onto a general factor while specific factors exist in parallel, it enables calculating $omega$-hierarchical ($omega_H$) and $omega$-subscale ($omega_(H S)$)) coefficients, moving beyond simple sum-score reliability.

Key characteristics of bifactor models that have supported its popularization include:

- #strong[Superior Fit:] Bifactor models frequently show better statistical fit for multidimensional data compared to traditional higher-order models, driving their adoption in psychology, personality, cognitive, and medical outcomes research. We should note here that superior fit has also been an area of criticism, with some critics arguing that bifactors have a best fit propensity, that is, they will provide a best fit to almost any data @bader_2022
- #strong[Precision in Reliability:] They allow researchers to determine how much variance in a score is due to the general factor vs.~specific subdomain factors. This partitioning of variance is a powerful element of the next characteristic.
- #strong[Separating General and Specific Variance:] Bifactor models allow for the calculation of reliability for a "general factor" while simultaneously accounting for, and measuring, the variance of specific, narrower group factors.
- #strong[Validation Tool:] It has become standard for evaluating the structure of complex constructs, facilitating the use of other model-based indices like Explained Common Variance (ECV) to determine if a set of items can be treated as essentially unidimensional @reise_2018@rodriguez_2016a@rodriguez_2016b.

Keep in mind that a bifactor model is typically used to assess how multiple scales might share variance common to a general factor that influences all items, and how they share variance common to a group factor (sometimes called a specific factor). For example, in the analysis described below we hypothesize that items on the three scales (academic motivation, school connectedness, and academic press) not only measure each construct (group factor) but also measure a general factor we call school climate (see #cite(<bates_2026>, form: "prose")). The general factor and group factors are kept orthogonal in the estimation process (orthogonality means that the latent factors are uncorrelated with each other). Because they are orthogonal, each factor --- both the general and each group factor --- provides completely separate information about the construct through factor loadings.

==== OmegaH
<omegah-1>
The following equation shows how $omega$-hierarchical is computed once a model has been fitted.

$ omega_H = frac(\( sum lambda_(g e n e r a l) \)^2, \( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(A M) \)^2 + sum lambda_(S C) \)^2 + sum lambda_(A P) \)^2 + sum \( 1 - h_i^2 \)) $ The components of the equation are defined as follows:

- The numerator term $\( sum lambda_(g e n e r a l) \)^2$ is the sum of the general factor loadings squared. It represents the general score variance explained as a function of the item factor loadings.

- The denominator term $\( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(A M) \)^2 + sum lambda_(S C) \)^2 + sum lambda_(A P) \)^2 + sum \( 1 - h_i^2 \)$ is the sum of the general factor loadings squared, group factor loadings squared, and the sum of the error (1 - communality).

Omega hierarchical measures the amount of variance in observed scores that is accounted for by the general factor after controlling for the variance explained by the group/specific factors. It also can be interpreted as the portion of true score variance solely due to the general construct. A value of 0.80, for instance, implies that 80% of the variance in the total scale score is accounted for by the general factor, and not the specific group factors or measurement error.

==== OmegaHS
<omegahs-1>
The following equation shows how omega hierarchical subscale is computed once a model has been fitted.

$ omega_(H S) = frac(\( sum_(i = 1)^k lambda_(upright("group")) \)^2, \( sum_(i = 1)^k lambda_(g e n e r a l) \)^2 + \( lambda_(upright("group")) \)^2 + sum_(i = 1)^k sum \( 1 - h_i^2 \)) $

The components of the equation are defined as follows (note: this equation is for each group:

- The numerator term $\( sum_(i = 1)^k lambda_(\, upright("group")) \)^2$ is the sum of the group factor loadings squared. It represents the score variance for that group explained as a function of the item factor loadings.

- The denominator term $\( sum lambda_(g e n e r a l) \)^2 + \( sum lambda_(g r o u p) \)^2 + sum \( 1 - h_i^2 \)$ is the sum of the group factor loadings squared and the sum of the group error (1 - communality).

Omega hierarchical subscale coefficients represent the proportion of subscale score variance attributable to a specific group factor, after removing variance explained by the general factor. It indicates if subscores have enough unique, reliable variance (typically (\>0.50) or (0.60)) to be useful beyond the total score.

==== Explained Common Variance
<explained-common-variance>
Another index in bifactor modeling --- Explained Common Variance --- is a key diagnostic statistic measuring the proportion of common variance explained by the general factor. It helps to determine if a scale is essentially unidimensional, with high ECV (generally \> .60--.70) suggesting that a single general factor is sufficient for interpretation, despite multidimensional structure. Stated another way, ECV provides a basis for deciding to score a scale using the general factor to create those scores, even in the presence of sub-scales @reise_2013.

== The Study
<the-study>
In the remainder of the vignette, we will examining the reliability of three scales that are a part of the Community and Youth Collaborative Institute School Experience Surveys compendium @anderson_2020. The scales and items are:

#strong[Academic Motivation]

+ I have a positive attitude towards school
+ I feel I have made the most of my school experiences so far
+ I like the challenges of learning new things in school
+ I am confident in my ability to manage my school work
+ I feel my school experience is preparing me well for adulthood

#strong[School Connectedness]

+ I enjoy coming to school
+ I am proud to be a student at my school
+ I feel like I belong at my school

#strong[Academic Press]

+ Decisions at my school always focus on what is best for learning
+ My teachers provide helpful feedback to students about their academic performance
+ My teachers monitor whether students are learning on a regular basis
+ My school values students' learning

The response scale for all items was #emph[Strongly disagree], #emph[Disagree], #emph[Neither disagree or agree], #emph[Agree], and #emph[Strongly agree].

The data for the vignette came from 2347 middle and high school students. The data were collected as a part of a comprehensive school-wide needs assessment. We load the data file with the following commands. Note that we also create three individual scales for our #emph[unidim] and #emph[alpha] analyses.

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#StringTok("\"bifactor_12_item.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],
[#NormalTok("motivation ");#OtherTok("<-");#NormalTok(" (data[");#FunctionTok("c");#NormalTok("(");#DecValTok("1");#SpecialCharTok(":");#DecValTok("5");#NormalTok(")])");],
[#NormalTok("connectedness ");#OtherTok("<-");#NormalTok(" (data[");#FunctionTok("c");#NormalTok("(");#DecValTok("6");#SpecialCharTok(":");#DecValTok("8");#NormalTok(")])");],
[#NormalTok("press ");#OtherTok("<-");#NormalTok(" (data[");#FunctionTok("c");#NormalTok("(");#DecValTok("9");#SpecialCharTok(":");#DecValTok("12");#NormalTok(")])");],));
]
== Load Packages and Data Set
<load-packages-and-data-set>
We used the following packages for various analyses and reporting tasks:

- the #emph[psych] package @revelle_2025
- the #emph[lavaan] package @rosseel_2012
- the #emph[BifactorIndicesCalculator] package @dueber_2025
- the #emph[semTools] package @semtools_2025
- the #emph[dplyr] package @dplyr_2023
- the #emph[tidyr] package @tidyr_2024
- the #emph[knitr] package @knitr_2014

We load the packages as follows:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#FunctionTok("library");#NormalTok("(psych)");],
[#FunctionTok("library");#NormalTok("(lavaan)");],
[#FunctionTok("library");#NormalTok("(BifactorIndicesCalculator)");],
[#FunctionTok("library");#NormalTok("(semTools)");],
[#FunctionTok("library");#NormalTok("(dplyr) ");],
[#FunctionTok("library");#NormalTok("(tidyr)");],
[#FunctionTok("library");#NormalTok("(knitr)");],));
]
== Reliability for a Single Scale
<reliability-for-a-single-scale>
In this section, we take a look at both coefficient alpha and omega for each of our single scales. This is probably the most common application of reliability assessment. Before we compute alpha, we need to assess the key assumptions of unidimensionality and tau-equivalence for each scale.

=== Assessing Assumptions for the Three Scales
<assessing-assumptions-for-the-three-scales>
For this analysis, we use a fairly new function in the #emph[psych] package called the #emph[unidim] function. #emph[unidim] was designed to assess scale homogeneity and unidimensionality in a simple, compact format. In addition to presenting a unidimensionality index, it also computes a similar index for tau-equivalence fit and congeneric fit @revelle_2025a.

==== Academic Motivation Assumptions
<academic-motivation-assumptions>
We start first with a #emph[unidim] assessment of the Academic Motivation scale:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],
[#NormalTok("uni_motive ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("unidim");#NormalTok("(motivation, ");#AttributeTok("cor =");#NormalTok(" ");#StringTok("\"poly\"");#NormalTok(")");],
[#NormalTok("uni_motive");#SpecialCharTok("$");#NormalTok("uni");],));
#block[
#Skylighting(([#NormalTok("       u      tau    rho_c    alpha     av.r median.r      CFI      ECV ");],
[#NormalTok("   0.990    0.991    0.999    0.839    0.511    0.488    0.989    0.920 ");],
[#NormalTok("   F1/F2      MAP ");],
[#NormalTok("   5.340    0.066 ");],));
]
]
There are three indices in this output of interest to us: #emph[u], #emph[tau], and #emph[rho-c]. #emph[u] is the primary index of unidimensionality. It has a score range of 0 - 1 where higher values correspond to higher degrees of unidimensionality. Our obtained value of .99 indicates that the academic motivation scale is acceptably unidimensional. Tau is a similar index measuring tau-equivalence. It, too, has a 0 - 1 range with higher values corresponding to more acceptable levels of tau- equivalence. Our obtained value of .99 indicates our scale is essentially tau-equivalent.

==== School Connectedness Assumptions
<school-connectedness-assumptions>
Next, we assess the Academic Motivation scale assumptions:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("uni_connect ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("unidim");#NormalTok("(connectedness, ");#AttributeTok("cor =");#NormalTok(" ");#StringTok("\"poly\"");#NormalTok(")");],
[#NormalTok("uni_connect");#SpecialCharTok("$");#NormalTok("uni");],));
#block[
#Skylighting(([#NormalTok("       u      tau    rho_c    alpha     av.r median.r      CFI      ECV ");],
[#NormalTok("   0.995    0.995    1.000    0.865    0.682    0.686    1.000    0.687 ");],
[#NormalTok("   F1/F2      MAP ");],
[#NormalTok("   6.160    0.256 ");],));
]
]
We see from the results that the scale is both unidimensional and essentally tau-equivalent.

==== Academic Press Assumptions
<academic-press-assumptions>
Finally, we assess the Academic Press scale assumptions:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("uni_press ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("unidim");#NormalTok("(press)");],
[#NormalTok("uni_press");#SpecialCharTok("$");#NormalTok("uni");],));
#block[
#Skylighting(([#NormalTok("       u      tau    rho_c    alpha     av.r median.r      CFI      ECV ");],
[#NormalTok("   0.993    0.994    0.999    0.835    0.559    0.567    0.982    0.916 ");],
[#NormalTok("   F1/F2      MAP ");],
[#NormalTok("   5.011    0.120 ");],));
]
]
We see from the results that the scale is both unidimensional and essentally tau-equivalent.

=== Coefficient Alpha for the Three Scales
<coefficient-alpha-for-the-three-scales>
Once we have concluded that our scales met the assumptions of unidimensionality and tau-equivalence, we proceed to estimate coefficient alphas for each scale. We use the #emph[alpha] function in the #emph[psych] package to compute the scale reliabilities.

==== Acamdemic Motivation
<acamdemic-motivation>
First, we compute alpha for the academic motivation scale:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("alpha_mot ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("alpha");#NormalTok("(motivation)");],
[#NormalTok("alpha_mot");#SpecialCharTok("$");#NormalTok("total");#SpecialCharTok("$");#NormalTok("raw_alpha");],));
#block[
#Skylighting(([#NormalTok("[1] 0.807");],));
]
]
Using an often-cited cutoff value of .70 as a guide, we interpret our obtained value = .807 as acceptable, and conclude that our items consistently measure our academic motivation construct. However, we should stress here that uncritically using cutoffs is not good practice. A better practice is to consider the context in which the scale score is to used. A scale designed to measure high-stakes constructs like depression or anxiety should have high reliability (say \>= .90), whereas a general purpose scale for use in a survey might tolerate a slightly lower reliability (say \>= .70). You, as the scale user, should be the determinant of acceptable reliability.

==== School Connectedness
<school-connectedness>
Next, we compute alpha for the school connectedness scale:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("alpha_con ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("alpha");#NormalTok("(connectedness)");],
[#NormalTok("alpha_con");#SpecialCharTok("$");#NormalTok("total");#SpecialCharTok("$");#NormalTok("raw_alpha");],));
#block[
#Skylighting(([#NormalTok("[1] 0.831");],));
]
]
Using the caveats discussed above, we interpret our obtained value = .831 as acceptable, and conclude that our items consistently measure our school connectedness construct.

==== Academic Press
<academic-press>
Finally, we compute alpha for the academic press scale:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("alpha_pre ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("alpha");#NormalTok("(press)");],
[#NormalTok("alpha_pre");#SpecialCharTok("$");#NormalTok("total");#SpecialCharTok("$");#NormalTok("raw_alpha");],));
#block[
#Skylighting(([#NormalTok("[1] 0.835");],));
]
]
We see that our obtained value = .835 is acceptable, and conclude that our items consistently measure the academic press construct.

=== Omega for the Three Scales
<omega-for-the-three-scales>
Next, we turn our attention to the index of model-based reliability - omega. Because computing omega requires that a model be fitted, we start with #emph[lavaan] CFA model for each scale.

==== Academic Motivation
<academic-motivation>
Our #emph[lavaan] syntax for CFA model for Academic Motivation scale is specified as follows:

#block[
#Skylighting(([#NormalTok("model.mot ");#OtherTok("<-");#NormalTok(" ");#StringTok("'motivation =~ am.1 + am.2 + am.3 + am.4  + am.5'");],
[#NormalTok("mot.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" model.mot, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
After fitting the model, we need to examine various fit indexes to assess model plausibility. Following suggestions of #cite(<flora_2020>, form: "prose") we focus on The root mean square error of approximation (RMSEA), comparative fit index (CFI), Tucker-Lewis fit index (TLI), and the standardized root mean square error (SRMR) coefficients. For the RMSEA, a cutoff value of \<= .08 suggests a plausible model. For the CFI and TFI a cutoff value of \>= .95 indicates better model fit. Finally, a SRMR cutoff value of \<= .08 suggests that the actual correlation matrix and the model-predicted correlation matrix has a reasonably close fit.

#block[
#Skylighting(([#FunctionTok("fitmeasures");#NormalTok("(mot.fit, ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                                      ");#StringTok("\"tli.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.056                 0.041                 0.073 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                0.995                 0.990                 0.018 ");],));
]
]
Our obtained coefficients of RMSEA = .056, CFI = .995, TLI = .990, and SRMR = .018 indicate that this is an acceptable model. The implication is that we can interpret our obtained model-based omega coefficient shown below with faith that it based on a good model.

We compute an omega reliability coefficient using the #emph[BifctorIndicesCalculator] package:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],
[#NormalTok("motivation.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bifactorIndices");#NormalTok("(mot.fit)");],
[#NormalTok("motivation.fit");#SpecialCharTok("$");#NormalTok("FactorLevelIndices");#SpecialCharTok("$");#NormalTok("Omega");],));
#block[
#Skylighting(([#NormalTok("[1] 0.81");],));
]
]
Our obtained omega value = .81 means that 81 percent of the variance in our Academic Motivation scale is estimated to be true score variance, while the remaining 19 percent is due to measurement error. Similar to interpreting coefficient alpha, interpreting when an omega coefficient indicates that a scale is reliable enough for applied use is somewhat of an art. There has been a suggestion that an omega value of .70 is a standard "rule of thumb" for an acceptable level of reliability (which would correspond to 30 percent error) but, again, use context is a critical determinant of acceptability.

==== School Connectedness
<school-connectedness-1>
Fitting this model is interesting. In CFA, a model with only three items is "just-identified" which means, in practical terms, that it has zero degrees of freedom (df = 0). Thus, the model implies there are as many parameters to be estimated as there are data points (variances and covariances), which leads to a perfectly fitting model (e.g., RMSEA = 0; CFI = 1).

Our #emph[lavaan] syntax for the School Connectedness scale is specified below.

#block[
#Skylighting(([#NormalTok("model.connect ");#OtherTok("<-");#NormalTok(" ");#StringTok("'connectedness =~ sc.1 + sc.2 + sc.3'");],
[#NormalTok("connect.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" model.connect, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#Skylighting(([#FunctionTok("fitmeasures");#NormalTok("(connect.fit, ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                                      ");#StringTok("\"tli.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                    0                     0                     0 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                    1                     1                     0 ");],));
]
]
Our obtained coefficients of RMSEA = .00, CFI = 1, TLI = 1, and SRMR = 0 are functions of our just-identified model.

Although fit indices are not produced in our model, other coefficients are estimated. An alternative to model assessment is to examine standardized factor loadings where a set of strong factor loadings (\>= .70) suggest a good fitting model.

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(connect.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item=");#NormalTok("rhs, ");#AttributeTok("Beta=");#NormalTok("std.all, ");#AttributeTok("SE=");#NormalTok("se, ");#AttributeTok("Z=");#NormalTok("z, ");#StringTok("'p-value'");#OtherTok("=");#NormalTok("pvalue)");],));
#block[
#Skylighting(([#NormalTok("  Item Beta    SE   Z p.value");],
[#NormalTok("1 sc.1 0.76 0.011  71       0");],
[#NormalTok("2 sc.2 0.90 0.008 109       0");],
[#NormalTok("3 sc.3 0.82 0.009  86       0");],));
]
]
The factor loadings shown above suggest that each item has a substantive relationship with the latent factor of school connectedness. Item 2 (I am proud to be a student at my school) has a particularly strong relationship (= .901) with school connectedness.

We compute an omega reliability coefficient for the scale:

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("connected.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bifactorIndices");#NormalTok("(connect.fit)");],
[#NormalTok("connected.fit");#SpecialCharTok("$");#NormalTok("FactorLevelIndices");#SpecialCharTok("$");#NormalTok("Omega");],));
#block[
#Skylighting(([#NormalTok("[1] 0.831");],));
]
]
The Omega value of .83 here means that 83 percent of the variance in our School Connectedness scale is estimated to be true score variance, while the remaining 17 percent is due to measurement error.

==== Academic Press
<academic-press-1>
Finally, our #emph[lavaan] syntax for fitting that Academic Motivation scale is:

#block[
#Skylighting(([#NormalTok("model.press ");#OtherTok("<-");#NormalTok(" ");#StringTok("'motivation =~ ap.1 + ap.2 + ap.3 + ap.4'");],
[#NormalTok("press.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" model.press, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#Skylighting(([#FunctionTok("fitmeasures");#NormalTok("(press.fit, ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                                      ");#StringTok("\"tli.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.132                 0.109                 0.157 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                0.992                 0.976                 0.024 ");],));
]
]
Our obtained coefficients of RMSEA = .132, CFI = .992, TLI = .976, and SRMR = .028 present a mixed picture about this model's fit. All of the indices except the RMSEA = .132 support a plausible model. However, technically a model is rejected if any major fit index falls outside the acceptable range. There has been a suggestion that with a model with only a few indicators, a high RMSEA is not necessarily discounting if the srmr and CFI values are both acceptable (as in our case).

To further assess model plausibility, we examine our standardized factor loadings. High loadings would provide additional evidence the acceptability of our model.

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(press.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item=");#NormalTok("rhs, ");#AttributeTok("Beta=");#NormalTok("std.all, ");#AttributeTok("SE=");#NormalTok("se, ");#AttributeTok("Z=");#NormalTok("z, ");#StringTok("'p-value'");#OtherTok("=");#NormalTok("pvalue)");],));
#block[
#Skylighting(([#NormalTok("  Item  Beta    SE    Z p.value");],
[#NormalTok("1 ap.1 0.747 0.011 69.8       0");],
[#NormalTok("2 ap.2 0.773 0.010 78.5       0");],
[#NormalTok("3 ap.3 0.814 0.009 88.7       0");],
[#NormalTok("4 ap.4 0.832 0.009 93.5       0");],));
]
]
We see that our standardized factor loadings all exceed the cutoff \>= . 70. Because this additional evidence supports our model, we compute an omega for the scale.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("aca_press.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bifactorIndices");#NormalTok("(press.fit)");],
[#NormalTok("aca_press.fit");#SpecialCharTok("$");#NormalTok("FactorLevelIndices");#SpecialCharTok("$");#NormalTok("Omega");],));
#block[
#Skylighting(([#NormalTok("[1] 0.834");],));
]
]
Similar to school connectedness. the omega value of .83 means that 83 percent of the variance in our Academic Press scale is estimated to be true score variance, while the remaining 17 percent is due to measurement error.

=== Summary of Our Single Scale Analysis
<summary-of-our-single-scale-analysis>
In summary, after determining that necessary assumptions were met for each scale for alpha, we computed both alpha and omega reliabilities. They are summarized as follows:

- Academic Motivation
  - alpha = .801
  - omega = .812
- School connectedness
  - alpha = .831
  - omega = .831
- Academic Press
  - alpha = .835
  - omega = .834

A couple of comments about these reliabilities coefficients are in order. First, the cynical alpha fan might say what is the big deal about omega. The coefficients for alpha and omega are equal or nearly equal. However, recall that both alpha and omega assume that the scale is unidimensional and alpha adds the further assumption of tau-equivalence. Our #emph[unidim] analysis found that all three of the scales met both assumptions. Given that, it is no surprise that our coefficients are very similar @savalei_2019.

Also, another reason for this similarity is that these scales have evolved over time, items have been modified in a series of applied studies, the upshot being that we would expect mature scales to have similar reliabilities. The same might not be true for newly developed scales or for scales used in substantively different populations.

Finally, alpha and omega reliability coefficients are unlikely to be similar when the strict assumptions of tau-equivalence is not met. In the case where these is a violation of tau-equivalence, omega is the preferred measure of reliability @flora_2020@savalei_2019.

== Reliability for Bifactor Models
<reliability-for-bifactor-models>
When dealing with scales that might be related (that is, they might be measuring a construct in common), a lesson learned from bifactor modeling research is that the situation where a general factor is present is common in many cases (this cuts across discipline such as psychology, medical outcomes, education, personality research, etc.). Guided by this research, we hypothesized that a general factor --- we call it school climate --- is common to our Academic Motivation, School Connectedness, and Academic Motivation scales @bates_2026.

We start by examining the bivariate correlations between the scale scores. High correlations would suggest that the scales do, in fact, measure something in common.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("2");#NormalTok(")");],
[#FunctionTok("cor");#NormalTok("(scores)");],));
#block[
#Skylighting(([#NormalTok("                 motivation_score connect_score press_score");],
[#NormalTok("motivation_score             1.00          0.74        0.63");],
[#NormalTok("connect_score                0.74          1.00        0.60");],
[#NormalTok("press_score                  0.63          0.60        1.00");],));
]
]
We see that the scale correlations are quite high. The highest correlation ( = .74) is between academic motivation and school connectedness. The lowest correlation (= .60) is between academic press and school connectedness. The high correlations indicate that the scales do measure something in common, and that a bifactor analysis would be an appropriate way to model our data.

We use the following #emph[lavaan] syntax to specify our bifactor model:

#block[
#Skylighting(([#NormalTok("model.bi ");#OtherTok("<-");#NormalTok(" ");#StringTok("'general =~ am.1 + am.2 + am.3 + am.4  + am.5 +");],
[#StringTok("                        sc.1 + sc.2 + sc.3 + ");],
[#StringTok("                        ap.1 + ap.2 + ap.3 + ap.4 ");],
[#StringTok("              motivation =~ am.1 + am.2 + am.3 + am.4  + am.5 ");],
[#StringTok("              connectedness =~ sc.1 + sc.2 + sc.3");],
[#StringTok("              press =~ ap.1 + ap.2 + ap.3 + ap.4'");],
[#DocumentationTok("## Fit Model");],
[#NormalTok("bi.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("sem");#NormalTok("(");#AttributeTok("model =");#NormalTok(" model.bi, ");],
[#NormalTok("              ");#AttributeTok("data =");#NormalTok(" data,");],
[#NormalTok("              ");#AttributeTok("orthogonal =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],
[],
[#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bifactor_indices ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("bifactorIndices");#NormalTok("(bi.fit)");],));
]
#block[
#Skylighting(([#FunctionTok("fitmeasures");#NormalTok("(bi.fit, ");#AttributeTok("fit.measures =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"cfi.scaled\"");#NormalTok(", ");],
[#NormalTok("                                      ");#StringTok("\"tli.scaled\"");#NormalTok(",");],
[#NormalTok("                                      ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.086                 0.081                 0.091 ");],
[#NormalTok("           cfi.scaled            tli.scaled                  srmr ");],
[#NormalTok("                0.978                 0.966                 0.030 ");],));
]
]
Our obtained coefficients of RMSEA = .86, CFI = .978, TLI = .966, and SRMR = .030 meet all of the cutoffs for model acceptability.

The next step in a bifactor analysis is to carefully examine the factor loadings shown below. Recall that these loading are a product of orthogonality, that is, all factor loadings --- general, academic motivation (AM), school connectedness (SC), and academic press (AP) --- are estimates made after controlling for the effects of every other factor in the model.

#block[
#block[
#Skylighting(([#NormalTok("     general motivation connectedness press");],
[#NormalTok("am.1   0.832      0.096                    ");],
[#NormalTok("am.2   0.645      0.249                    ");],
[#NormalTok("am.3   0.659      0.252                    ");],
[#NormalTok("am.4   0.560      0.484                    ");],
[#NormalTok("am.5   0.751      0.015                    ");],
[#NormalTok("sc.1   0.801                     0.09      ");],
[#NormalTok("sc.2   0.802                    0.486      ");],
[#NormalTok("sc.3   0.745                    0.286      ");],
[#NormalTok("ap.1   0.696                          0.329");],
[#NormalTok("ap.2   0.590                          0.499");],
[#NormalTok("ap.3   0.552                          0.642");],
[#NormalTok("ap.4   0.671                          0.473");],));
]
]
First, we can see that loading on the general factor are fairly high for all items ranging from .55 (ap.3) to .83 (am.1). Using .50 as a cutoff, we consider all of these loadings to be substantive. We see that the loadings for academic motivation, after controlling for the effects of the general factor and the factors are quite low, with none exceeding .50, The same can be said for the school connectedness scale. One item academic press item (ap.3) exceeded the .50 cutoff (ap.3). This loading pattern indicates that there is a dominant general factor that we should further examine.

We do that by looking at model level indices. We followed suggestions that two bifactor model coefficients and their cutoff values are useful in making the decision that a multidimensional bifactor model can be scored as unidimensional: an EVC ≥ .60 and an omegaH ≥ .70 @reise_2013.

#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#NormalTok("bifactor_indices");#SpecialCharTok("$");#NormalTok("ModelLevelIndices");],));
#block[
#Skylighting(([#NormalTok("   ECV.general            PUC  Omega.general OmegaH.general ");],
[#NormalTok("         0.776          0.712          0.928          0.864 ");],));
]
]
Our obtained ECV.general was .77, indicating that 77% of the common variance among items was attributable to the general factor, with the remaining 23% attributable to group factors. The ECV coefficient measures factor strength with higher values corresponding to increased strength. Although there is no recommended cutoff for assessing factor strength via the ECV, our general factor accounted for just over three-quarters of the common variance which we interpreted as substantive.

The omegaH.general coefficient represents the proportion of variance in total scale scores (true score variance) accounted for by the single general factor, after controlling for the variance explained by group factors and measurement error. A High (\> .75) omegaH value indicates that the total scale score reflects a single, dominant, stable, person-specific latent construct, and can be an indicator suggesting that subscales may not be needed for scoring @reise_2013. Our omegaH = .863 indicates that the general factor accounts for 86% of the true score variance in our scores and, coupled with the ECV - .77, indicates that these 12 items can be reliably scored as measures of the school climate general construct.

As indicted above, a strong general factor could suggest that subscale scoring might not be indicated. We can examine this in the factor level indices output shown below.

#block[
#Skylighting(([#NormalTok("bifactor_indices");#SpecialCharTok("$");#NormalTok("FactorLevelIndices");],));
#block[
#Skylighting(([#NormalTok("              ECV_SS ECV_SG ECV_GS Omega OmegaH     H    FD");],
[#NormalTok("general        0.776 0.7759  0.776 0.928 0.8639 0.929 0.952");],
[#NormalTok("motivation     0.132 0.0490  0.868 0.827 0.0718 0.310 0.612");],
[#NormalTok("connectedness  0.150 0.0432  0.850 0.845 0.0970 0.289 0.735");],
[#NormalTok("press          0.385 0.1318  0.615 0.848 0.3150 0.591 0.825");],));
]
]
In this output, we are primarily interested in the omegaH values for each subscale (these values are omegaHS coefficients although they are not labelled as such). You can see that once general factor factor variance has been partitioned out, subscale reliabilities are considerably smaller than their omega counterparts. This is particularly true for the academic motivation (= .07) and school connectedness (= .10). The academic press omegaHS value (= .32) does have a higher omegaHS value, but it is well below the suggested cutoff of .50 needed to justify using the subscale scores.

=== Summary of Our Bifactor Analysis
<summary-of-our-bifactor-analysis>
These coefficient were key for interpreting our bifactor reliability analysis:

- ECV = .776
- omegaH = .864 for the General Factor
- omegaHS = .072 for Academic Motivation
- omegaHS = .097 for School Connectedness
- omegaHS = .315 for Academic Press

Taken together, the obtained ECV = .776 and omegaH = .864 made a strong argument for treating the 12-item scale as unidimensional and scoring it as such (by using, for example, a sum score). The low omegaHS coefficients rule out the use of these individual scales in the context of the strong general factor. They are not measures that have acceptable reliability in this context.

== Recommendations
<recommendations>
In conclusion, we recommend the following for social work measurement researchers when considering and reporting the reliability of a scale:

- Reporting alpha should be accompanied by a discussion about how the assumptions of tau-equivalence and unidimensionality were assessed (#emph[unidim] is a perfect tool for that assessment). In the event that assumptions were not met, if a researcher proceeds to report and interpret alpha an effort should be to discuss why that alpha should be taken seriously.
- In the case of omega, we recommend that details about the fit of the model used to compute omega be reported (using RMSEA, CFI, TLI, srmr). An omega estimated from a poorly fitting model should be be cautiously reported with caveats noted.
- Researchers should avoid perfunctory interpretations about the strength of either alpha or omega. As we noted above, a cutoff values should be considered relative to the importance of a scale's use. High stakes clinical scales, for example, should have high cutoffs for acceptability.
- In any measurement study, an effort should be made to tie results back into a validity-based argument for that scale.

== References
<references-9>
= Measurement Models
<measurement-models>
== Introduction
<introduction-10>
In this chapter we take a look at various confirmatory factor analysis measurement (CFA) models. As we discussed in prior chapters, CFA is powerful latent variable technique that is quite flexible and useful in examining the relationship between measured variables (e.g., responses to scale items) and one or more latent variables.

== Models
<models>
Generally, there are four measurement models available for our consideration: a one-factor model, a correlated-factors model, a second-order factor model, and a bifactor model @cimino_2020@reise_2012. A path diagram for each model is shown in Figure 1 below.

#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#figure([#box(image("one-factor.png", alt: "One-factor", width: 85%))],
  caption: [
    One-factor
  ]
)

],
  rect(stroke: none, width: 100%)[
#figure([#box(image("correlated-factors.png", alt: "Correlated-factors", width: 80%))],
  caption: [
    Correlated-factors
  ]
)

],
)
#grid(
columns: (1fr, 1fr), gutter: 1em, rows: 1,
  rect(stroke: none, width: 100%)[
#figure([#box(image("second-order.png", alt: "Second-order", width: 93%))],
  caption: [
    Second-order
  ]
)

],
  rect(stroke: none, width: 100%)[
#figure([#box(image("bifactor.png", alt: "Bifactor", width: 110%))],
  caption: [
    Bifactor
  ]
)

],
)
Figure 1. Measurement Models

=== One-factor Model
<one-factor-model-1>
A one-factor model (aka general factor or unidimensional model) is a basic measurement model where each item is specified to load on a single factor. In this model, the assumption is that the factor accounts for the shared variance among three or more observed indicators (e.g., test items, clinical scales or survey questions). The item-factor relationship is shown in the one-factor path diagram where arrows run from the factor (G) to each item. Estimated factor loadings measure the strength of the relationship between each item and the factor.

Key characteristics of a one-factor model include:

- The model assumes the construct being measured is one-dimensional. All items are designed to measure the same factor.
- Each item loads onto only one factor.
- Once the influence of the single factor is accounted for, the error terms (unique variances) of the items are completely uncorrelated with one another.

=== Correlated-factors Model
<correlated-factors-model>
A correlated-factors model is applicable in situations where two or more factors are measured and the goal is to assess these multiple distinct but related factors without considering a higher-order overarching factor. The model is illustrated in the correlated-factor path diagram. In this example, there are three factors (BP, D, A) with each measured by a set of items (Note that items measure only one factor). The two headed arrows linking factors indicate that the factors are correlated.

Key characteristics of a correlated factors model include:

- Each factor should include several items, with no items significantly loading across factors.
- Each factor represents a unique construct and factors are allowed to correlate.

=== Second-order Model
<second-order-model>
A second-order factor model may be called for when the first order factors are highly correlated and thus share variance that can be accounted for by a higher order factor @chen_2006. This model is useful in situations where the measurement goal is to evaluate an over-arching factor and multiple sub-factors. This model is illustrated in the second-order path diagram. Again, the item-factor relationship is indicated by arrows running from first-order factors to items. However, in this model, there is a second-order factor (G) that has arrows linking that factor and the first-order factors. These paths are technically regression coefficients (in CFA they are still referred to as loadings) that express the magnitude of the relationship between first-order factors and the second-order factor. If they are standardized, the loading coefficient squared measures the proportion of variance in a first-order factor accounted for or explained by the second-order factor.

Key characteristics of a second-order model include:

- The model has an hierarchical structure consisting of two levels of factors
  - First-order factors that directly influence items
  - Second-order factor(s) represent higher level constructs that directly influence first-order factors
- The second-order factor does not connect to items. Instead, its influence on items is fully mediated by first-order factors.
- Because the second-order factor rarely explains 100% of the variance in first-order factors, each first-order factor has its own residual or error variance.

=== Bifactor Model
<bifactor-model-1>
A bifactor model is a somewhat specialized measurement model designed to partition the variance of items into two distinct sources: a general factor that influences all items and multiple group (specific) factors that influence subsets of items @reise_2012. The model is illustrated in the bifactor path diagram. On the left side of the model, all items are influenced by the general factors as indicated by the item-general factor arrows. On the right side of the model, each item is influenced by one (and only one) group factor as indicated by item-group arrows.

Key characteristics of a bifactor model include:

- In model estimation, a defining restriction is that all factors --- general and group --- are constrained to be uncorrelated (orthogonal). This features allows the partitioning of item variance into two independent sources that are quite useful in model interpretation.
- In a bifactor model, each item has exactly two loadings --- one for the general factor and one for its designated group factor. Items are not allowed to load on more than one group factor.
- The model, then, systematically decomposes the total variance of every item into three non-overlapping components:
  - Variance explained by the general factor
  - Variance explained by the group factor
  - Variance that is unique to the item/measurement error

== Packages
<packages>
We use the #emph[lavaan] package @rosseel_2012 for the analysis of all models. Because our items use a seven-point response scale we treat them as continuous @rhemtulla_2012 and use the MLR estimator in our analysis. This maximum likelihood estimator is robust to violations of normality, which we test using the #emph[MVN] package @korkmaz_2014, and has the following strengths:

- It can deal with non-normal data
  - Standard errors and standard χ² test statistics can be wrong if data are skewed or kurtotic.
  - MLR uses a Huber-White sandwich estimator and a Yuan-Bentler correction to fix standard errors and test statistics without requiring normal distributions.
- It can deal with missing values
  - MLR works natively with Full Information Maximum Likelihood (FIML). It estimates models accurately using all available cases instead of dropping rows with missing values via listwise deletion.
- It provides robust fit indices
  - It automatically outputs scaled fit indices (such as robust CFI, TLI, and RMSEA) that reflect data non-normality.

Finally, we use the #emph[tidyr] @tidyr_2024, and #emph[dplyr] @dplyr_2023 packages to parse #emph[lavaan] output and format tables. We load the packages using the #strong[library] function as follows:

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(lavaan)");],
[#FunctionTok("library");#NormalTok("(tidyr)");],
[#FunctionTok("library");#NormalTok("(dplyr)");],
[#FunctionTok("library");#NormalTok("(MVN)");],));
]
== Data
<data>
The data we use are responses to items in the #emph[Brief Psychiatric Rating Scale - Children (BPRS-C)] which was created to provide a concise profile of childhood behavioral and emotional symptomatology @lachar_2001@overall_1982. We use the following scales and items:

#strong[Behavior problems (BP)]

+ Uncooperativeness
+ Hostility
+ Manipulativeness

#strong[Depression (D)]

+ Depressive mood
+ Feeling of inferiority
+ Suicidal ideation

#strong[Anxiety (A)]

+ Tension
+ Anxiety
+ Sleep difficulties

Items on the BPRS are assessed by a clinician using a 7-point severity scale (1-7) with 1 indicating “problem is not present” to 7 indicating “problem is extremely severe.” A value of 4 indicates moderate severity.

We read our file using the #strong[read.csv] function (with the standard arguments) and create a #strong[data] object that we call in all remaining analyses.

#block[
#Skylighting(([#NormalTok("data ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"bprs_c_3.csv\"");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                 ");#AttributeTok("sep=");#StringTok("\",\"");#NormalTok(")");],));
]
=== Data Description
<data-description>
First, it is helpful use the #strong[apply] function to do a quick look at response frequencies. This examination will tell us if we have sufficient numbers of responses in each category to continue with the analysis. The arguments for this are as follows: #strong[X = data] designates the data file, #strong[MARGIN = 2] indicates we want a column summary, and #strong[FUN = table] indicates we want results to be displayed in a table.

#block[
#Skylighting(([#FunctionTok("apply");#NormalTok("(");#AttributeTok("X =");#NormalTok(" data, ");],
[#NormalTok("      ");#AttributeTok("MARGIN =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("      ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  bp.1 bp.2 bp.3 d.1 d.2  d.3 a.1 a.2  a.3");],
[#NormalTok("1   88  141  110 286 248 1411 306 343 1017");],
[#NormalTok("2  163  235  188 382 266  357 333 288  382");],
[#NormalTok("3  363  429  393 596 477  299 532 494  379");],
[#NormalTok("4  606  593  566 640 606  161 603 554  325");],
[#NormalTok("5  543  497  513 314 427   93 375 409  158");],
[#NormalTok("6  488  384  413 162 291   63 188 244  109");],
[#NormalTok("7  158  130  226  29  94   25  72  77   39");],));
]
]
In the above output, we see the number of respondents who chose each of the seven response options. The distributions vary somewhat across the variables. For example, item d.3 (Suicide ideation) has a large number of responses in response option 1 (problem is not present) and tails of fairly quickly in the remaining response options. The same pattern can be seen for item a.3 (Sleep difficulties). In the other items, the bulk of responses are in response option 4 which corresponds to a moderate severity level.

Next we examine univariate statistics for the nine variables using the #strong[descriptives] function from the #emph[MVN] package.

#block[
#Skylighting(([#FunctionTok("descriptives");#NormalTok("(");#AttributeTok("data =");#NormalTok(" data)");],));
#block[
#Skylighting(([#NormalTok("        n     Mean  Std.Dev Median Min Max 25th 75th        Skew Kurtosis");],
[#NormalTok("bp.1 2409 4.431714 1.480075      4   1   7    3    6 -0.30179290 2.539526");],
[#NormalTok("bp.2 2409 4.138232 1.551305      4   1   7    3    5 -0.16093936 2.361216");],
[#NormalTok("bp.3 2409 4.381071 1.576427      4   1   7    3    6 -0.20383427 2.381641");],
[#NormalTok("d.1  2409 3.380241 1.440356      3   1   7    2    4  0.12244159 2.456020");],
[#NormalTok("d.2  2409 3.808219 1.594399      4   1   7    3    5 -0.04807456 2.301799");],
[#NormalTok("d.3  2409 1.944375 1.414294      1   1   7    1    3  1.56347108 4.761255");],
[#NormalTok("a.1  2409 3.523039 1.557984      4   1   7    2    5  0.10872290 2.372547");],
[#NormalTok("a.2  2409 3.596928 1.632775      4   1   7    2    5  0.02876591 2.197868");],
[#NormalTok("a.3  2409 2.463678 1.619938      2   1   7    1    4  0.88415779 2.813000");],));
]
]
We first look over the sample size, means, standard deviations, and minimum and maximum values for each variable to make sure they are what we expect. Since our data do not have missing values, the sample size is a consistent 2409 cases. The Min and Max values indicate there were no data entry problems (at least outside these values). The means and standard deviations appear to be plausible. The low means for item d.3 (= 1.94) and item a.3 (= 2.46) reflect the frequencies we saw in the #emph[apply] analysis. The skew values for these items (d.3 = 1.56, a.3 = .88) suggest that they are positively skewed although not to a unacceptable extent. All-in-all our data description indicate that things are in order.

=== Assessing Multivariate Normality
<assessing-multivariate-normality>
As noted, we use the #emph[MVN] package to test for multivariate normality. Specifically, we use the #emph[mardia] function which tests both skewness and kurtosis to assess multivariate normality in a multivariate data set. The threshold values using this test are evaluated based on p-values rather than direct score limits as follows:

- Multivariate Skewness p-value must be \> 0.05.
- Multivariate Kurtosis p-value must be \> 0.05.
- Failing either threshold means we reject the null hypothesis and conclude the data are not multivariate normal.

We call the #strong[mardia] function:

#block[
#Skylighting(([#FunctionTok("mardia");#NormalTok("(data)");],));
#block[
#Skylighting(([#NormalTok("             Test  Statistic       p.value     Method");],
[#NormalTok("1 Mardia Skewness 1895.34160 2.233250e-291 asymptotic");],
[#NormalTok("2 Mardia Kurtosis   29.47543 5.946649e-191 asymptotic");],));
]
]
In the above output, we see that both tests are statistically significant (\< 0.05) indicating that our data fails the multivariate normality test. This finding directly influences our decision about what estimator we should use to assess our models (see discussion below).

== Model Fit
<model-fit-2>
Next we fit each of the models and assess fit using a standard set of fit indices @browne_1992@hu_1999@marsh_2004@maydeu_2017@kline_2011:

- #emph[Chi-square, Degrees of freedom (df), and p-value]
  - When interpreting the probability (p-value) of chi-square the goal typically is to reject the null hypothesis and retain the research hypothesis. In CFA, the logic is reversed, we hope hope to retain the null hypothesis (that the obtained and estimated correlation matrices are close in value). Because chi-square is sensitive to sample size, in many cases with large sample it is virtually impossible to retain the null.
- #emph[Root mean square error of approximation (RMSEA)]
  - The RMSEA is a badness-of-fit measure in CFA. It is calculated using the model chi-square, the model degrees of freedom df, and the sample size N. Lower values mean a better fit.
  - Although there is some variability in recommended cut-offs, these are values we use:
    - Less than or equal to 0.05: Indicates a close fit or excellent fit to the data.
    - 0.06 to 0.08: Indicates a reasonable/moderate error of approximation and an acceptable fit.
    - 0.08 to 0.10: Indicates a mediocre fit.
    - Greater than 0.10: Indicates a poor fit; the model should typically be rejected
- #emph[Comparative Fit Index (CFI)]
  - The CFI is calculated by comparing the discrepancy of a target model (our model) to a baseline independence model (null model).
    - A CFI ≥ 0.95 is the Widely accepted threshold for a good or excellent model fit
- #emph[Standardized Root Mean Square Residual (SRMR)]
  - The standardized root mean square residual is calculated as the square root of the average of the squared standardized differences between observed and model-implied correlations.
    - Good Fit: An SRMR value of (0.05~or lower reflects a small average discrepancy between the data and the model.
    - Acceptable Fit: Values up to (0.08~are generally deemed acceptable in structural equation modeling.
    - Poor Fit: Values greater than (0.10~imply a noticeable lack of fit.

We use the scaled version of chi-square, RMSEA, and CFI estimates. These MLR scaled versions are corrected metrics for non-normal data and missing values. As discussed above, We determined that our data did not meet multivariate normality assumptions per our Mardia test, so these scaled versions are appropriate.

=== One-factor Model
<one-factor-model-2>
The #emph[lavaan] syntax for the one-factor model is shown below. In the first section, we create a #emph[lavaan] object called #strong[model.one]. This syntax tells #emph[lavaan] that we are designating a factor (latent variable) called #strong[one] using all of the items. In #emph[lavaan] this expression is referred to as a latent variable definition and uses the #strong[\=\~] operator to make the assignment. In words the expression reads: latent variable #strong[one] is measured by #strong[bp.1 + bp.2 + bp.3 + d.1 + d.2 + d.3 + a.1 + a.2 + a.3.]

In the second section, we create the object #strong[one.fit] using the #strong[CFA] function. The arguments we use for this function are:

- #strong[model = model.one] tells #emph[lavaan] to use the model we specified in the first section
- #strong[data = data] links the #strong[data] object we created
- #strong[ordered = FALSE] tells #emph[lavaan] not to treat our variables as ordered categorical variable (this is necessary for our MLR estimator)
- #strong[estimator = "MLR"] tells #emph[lavaan] to use the MLR estimator function
- #strong[std.lv = TRUE] indicates that #emph[lavaan] should fix the variance (and standard deviation) of the latent factor to 1.0.

#block[
#Skylighting(([#NormalTok("one.model ");#OtherTok("<-");#NormalTok(" ");#StringTok("'one =~ bp.1 + bp.2  + bp.3 +");],
[#StringTok("                     d.1 + d.2 + d.3 + ");],
[#StringTok("                     a.1 + a.2 + a.3'");],
[#NormalTok("one.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" one.model, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data, ");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"MLR\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#block[
#Skylighting(([#NormalTok("                   chisq.scaled df.scaled pvalue.scaled rmsea.scaled cfi.scaled");],
[#NormalTok("One Factor             2687.354        27             0        0.202      0.575");],
[#NormalTok("Correlated Factors           NA        NA            NA           NA         NA");],
[#NormalTok("Second Order                 NA        NA            NA           NA         NA");],
[#NormalTok("Bifactor                     NA        NA            NA           NA         NA");],
[#NormalTok("                    srmr");],
[#NormalTok("One Factor         0.117");],
[#NormalTok("Correlated Factors    NA");],
[#NormalTok("Second Order          NA");],
[#NormalTok("Bifactor              NA");],));
]
]
Model fit indexes are shown for our one-factor model in the above table (note: this is a running table that we add to after each model test). We see that our chi-square p-value is statistically significant which is expected given our large sample size. The RMSEA index (.202), CFI index (.575), and SRMR (.117) all exceed recommended cutoff. Given these results, we conclude that our one-factor model is not plausible.

Output from #emph[lavaan] is typically quite lengthy and includes a range of parameter estimates. To focus reporting estimates, it is helpful to parse the output and select the parameters of interest. We do that with the following syntax. First, we ask for parameter estimates using the #strong[parameterEstimates] function. The #strong[object = one.fit] argument links the object we created above and the #strong[standardized = TRUE] asks for standardized estimates. The #strong[%\>%] function (pipe)is quite helpful. It passes results from the #strong[parameterEstimates] function to the #strong[filter] function, and the #strong[op == "=\~"] argument asks for factor loadings in the output. That output is then passed via another #strong[%\>%] to the #strong[select] function. The arguments in this function simply select and rename columns using more familiar terms.

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" one.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Factor =");#NormalTok(" lhs, op, ");#AttributeTok("Item =");#NormalTok(" rhs, ");#AttributeTok("Std.all =");#NormalTok(" std.all, ");#AttributeTok("SE =");#NormalTok(" se, ");#AttributeTok("Z =");#NormalTok(" z, ");],
[#NormalTok("         ");#StringTok("'p-value'");#NormalTok(" ");#OtherTok("=");#NormalTok(" pvalue)");],));
#block[
#Skylighting(([#NormalTok("  Factor op Item Std.all    SE      Z p.value");],
[#NormalTok("1    one =~ bp.1   0.568 0.064 13.146       0");],
[#NormalTok("2    one =~ bp.2   0.614 0.061 15.550       0");],
[#NormalTok("3    one =~ bp.3   0.537 0.057 14.920       0");],
[#NormalTok("4    one =~  d.1   0.644 0.033 28.516       0");],
[#NormalTok("5    one =~  d.2   0.592 0.035 26.668       0");],
[#NormalTok("6    one =~  d.3   0.518 0.036 20.134       0");],
[#NormalTok("7    one =~  a.1   0.643 0.047 21.259       0");],
[#NormalTok("8    one =~  a.2   0.636 0.055 19.038       0");],
[#NormalTok("9    one =~  a.3   0.518 0.042 19.790       0");],));
]
]
This table is the output from the above syntax. The heart of the table is listed in the #strong[Std.all] column. Because we standardized both the factor and items, these coefficients can be interpreted as a correlation between an item and the #strong[one] factor. Although there is some variability in recommendations about what value constitutes acceptability, generally we want a item-factor correlation \> .70. This correlation corresponds to a proportion of variance accounted for in an item explained by a factor (see R2 values next). Our obtained one-factor loadings fall into a fair to moderate range.

The #strong[SE] value in the table is the standard error of a factor loading. It is a measure of the precision of the estimated parameter where smaller SEs indicate higher precision. The #strong[Z] value is the estimated factor loading divided by its SE. It indicates how many standard deviation units the estimated loading is from zero. Finally, the #strong[p.value] is the probability of getting a factor loading as large as our obtained values, assuming that the true population loading is zero. A #strong[p-value \< .05] indicates that a loading is statistically significant. For the one-factor model, our #strong[SEs] are small, our #strong[Z] values are large, and all #strong[p.values] indicate that our loadings are statistically significant.

We use a slightly modified version of our above factor loading syntax to obtain R2 estimates. In this syntax, we add the #strong[rsquare = TRUE] argument to the #strong[parameterEstimates] function, filter that output using the #strong[op == "r2"] syntax with the #strong[filter] function, and use the #strong[select] function to select item and R2 estimates.

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" one.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("rsquare =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"r2\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item =");#NormalTok(" lhs, ");#AttributeTok("R2 =");#NormalTok(" est)");],));
#block[
#Skylighting(([#NormalTok("  Item    R2");],
[#NormalTok("1 bp.1 0.323");],
[#NormalTok("2 bp.2 0.377");],
[#NormalTok("3 bp.3 0.288");],
[#NormalTok("4  d.1 0.414");],
[#NormalTok("5  d.2 0.350");],
[#NormalTok("6  d.3 0.268");],
[#NormalTok("7  a.1 0.414");],
[#NormalTok("8  a.2 0.404");],
[#NormalTok("9  a.3 0.269");],));
]
]
The amount of variance explained in each item is shown in the above table. The R2 values range from .268 (item d.3) to .414 (for items d.1 and a.1). We consider these values to be modest (for reference, a generally acceptable factor loading of .70 indicates that the variance explained in that item is 49 percent). We should also note that these R2 values also are referred to as communaliities ($h^2$) with unique and error variance referred to as 1 - $h^2$.

=== Correlated-factors Model
<correlated-factors-model-1>
The #emph[lavaan] syntax for the correlated-factor model is shown next. In the first section, we create a #emph[lavaan] object called #strong[cor.model]. This syntax tells #emph[lavaan] that we are designating three factors called #strong[beh\_probs], #strong[depression], and #strong[anxiety] where each factor is a function of the items used to represent it.

In the second section, we create the object #strong[cor.fit] using the #strong[CFA] function and use the same arguments we used for our one-factor model.

#block[
#Skylighting(([#NormalTok("cor.model ");#OtherTok("<-");#NormalTok(" ");#StringTok("'beh_probs =~ bp.1 + bp.2  + bp.3");],
[#StringTok("              depression =~ d.1 + d.2 + d.3");],
[#StringTok("              anxiety =~ a.1 + a.2 + a.3'");],
[#NormalTok("cor.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" cor.model, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data,");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"MLR\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#block[
#Skylighting(([#NormalTok("                   chisq.scaled df.scaled pvalue.scaled rmsea.scaled cfi.scaled");],
[#NormalTok("One Factor             2687.354        27             0        0.202      0.575");],
[#NormalTok("Correlated Factors      171.705        24             0        0.051      0.976");],
[#NormalTok("Second Order                 NA        NA            NA           NA         NA");],
[#NormalTok("Bifactor                     NA        NA            NA           NA         NA");],
[#NormalTok("                    srmr");],
[#NormalTok("One Factor         0.117");],
[#NormalTok("Correlated Factors 0.035");],
[#NormalTok("Second Order          NA");],
[#NormalTok("Bifactor              NA");],));
]
]
Model fit indexes are shown for our correlated-factor model in the above table. We see that our chi-square p-value is statistically significant, again which is expected given our large sample size. The RMSEA index (.051) and CFI index (.971), and the SRMR index (.035) are all acceptable. We conclude that the correlated factors model is plausible.

Next, we call for parameter estimates with the following syntax:

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" cor.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Factor =");#NormalTok(" lhs, op, ");#AttributeTok("Item =");#NormalTok(" rhs, ");#AttributeTok("Std.all =");#NormalTok(" std.all, ");#AttributeTok("SE =");#NormalTok(" se, ");#AttributeTok("Z =");#NormalTok(" z,");],
[#NormalTok("         ");#StringTok("'p-value'");#NormalTok(" ");#OtherTok("=");#NormalTok(" pvalue)");],));
#block[
#Skylighting(([#NormalTok("      Factor op Item Std.all    SE      Z p.value");],
[#NormalTok("1  beh_probs =~ bp.1   0.860 0.026 48.241       0");],
[#NormalTok("2  beh_probs =~ bp.2   0.845 0.027 48.591       0");],
[#NormalTok("3  beh_probs =~ bp.3   0.677 0.030 35.807       0");],
[#NormalTok("4 depression =~  d.1   0.794 0.028 40.871       0");],
[#NormalTok("5 depression =~  d.2   0.679 0.032 34.314       0");],
[#NormalTok("6 depression =~  d.3   0.602 0.034 25.311       0");],
[#NormalTok("7    anxiety =~  a.1   0.820 0.027 46.483       0");],
[#NormalTok("8    anxiety =~  a.2   0.840 0.029 47.288       0");],
[#NormalTok("9    anxiety =~  a.3   0.541 0.036 24.518       0");],));
]
]
In the above table, again we first focus on the #strong[Std.all] column. In the correlated factors model, these coefficients can be interpreted as a correlation between an item and the factor it represents. For example, items bp.1 (.860), bp.2 (.845), and bp.3 (.677) have substantive relationships with the #strong[beh\_prob] factor they measure. Again although there is some variability in recommendations about what value constitutes acceptability, generally we want a item-factor correlation \> .70 (although in this case we would be happy with loadings that are, say, \> .60). Using this cutoff, the anxiety - a.3 loading is one that might require further thought. All of our loadings have small SEs and are statistically significant.

Next, We call for R2 estimates using our standard syntax:

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" cor.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("rsquare =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"r2\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item =");#NormalTok(" lhs, ");#AttributeTok("R2 =");#NormalTok(" est)");],));
#block[
#Skylighting(([#NormalTok("  Item    R2");],
[#NormalTok("1 bp.1 0.740");],
[#NormalTok("2 bp.2 0.714");],
[#NormalTok("3 bp.3 0.458");],
[#NormalTok("4  d.1 0.630");],
[#NormalTok("5  d.2 0.461");],
[#NormalTok("6  d.3 0.362");],
[#NormalTok("7  a.1 0.673");],
[#NormalTok("8  a.2 0.705");],
[#NormalTok("9  a.3 0.293");],));
]
]
Our R2 estimates improve somewhat under the correlated-factors model. The values range from .293 (item a.3) to .740 (item bp.1). These R2 estimates suggest that items vary in how much variance is accounted for by the group factors (we actually saw that in the loadings).

Finally, for the correlated-factors model we are interested in just how correlated that factors are. The syntax for extracting factor correlations from #emph[lavaan] output is shown below. Most of this syntax has been discussed above. The key difference here is in the #strong[filter] function syntax. The arguments here ask that the output be filtered where the #strong[op == "#sub[]"] argument indicates we want correlations (the #strong[#sub[]] is the correlation assignment operator) and #strong[lhs != rhs] says to only do item pairs where they are not the same by using the comparison operator #strong[!=] (#strong[lhs] refers to "left hand side" and \*rhs\*\*” refers to "right hand side" items).

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" cor.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"~~\"");#NormalTok(" ");#SpecialCharTok("&");#NormalTok(" lhs ");#SpecialCharTok("!=");#NormalTok(" rhs) ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Factor_1 =");#NormalTok(" lhs, op, ");#AttributeTok("Factor_2 =");#NormalTok(" rhs, ");#AttributeTok("Cor =");#NormalTok(" std.all, ");#AttributeTok("SE =");#NormalTok(" se, ");#AttributeTok("Z =");#NormalTok(" z, ");],
[#NormalTok("         ");#StringTok("'p-value'");#NormalTok(" ");#OtherTok("=");#NormalTok(" pvalue)");],));
#block[
#Skylighting(([#NormalTok("    Factor_1 op   Factor_2   Cor    SE      Z p.value");],
[#NormalTok("1  beh_probs ~~ depression 0.464 0.024 19.689       0");],
[#NormalTok("2  beh_probs ~~    anxiety 0.372 0.024 15.190       0");],
[#NormalTok("3 depression ~~    anxiety 0.614 0.022 28.011       0");],));
]
]
The three item-tem pair correlations are shown above (#strong[Cor]). The smallest relationship is between #emph[beh\_probs] and #emph[anxiety] (.372). The largest relationship is between #emph[depression] and #emph[anxiety] (.614). These findings indicate the items are correlated from a moderate to large degree.

=== Second-Order Model
<second-order-model-1>
The #emph[lavaan] syntax for the second-order model is shown below. As usual, in the first section we create a #emph[lavaan] object called #strong[sec.model]. This syntax tells #emph[lavaan] that we are designating three called #strong[beh\_probs], #strong[depression], and #strong[anxiety] where each factor is a function of the items used to represent it. Further, we add a #strong[general] factor which is a function of the first three factors.

In the second section, we create the object #strong[sec.fit] using the #strong[CFA] function and the same arguments we used for our one-factor and correlated-factors models.

#block[
#Skylighting(([#NormalTok("sec.model ");#OtherTok("<-");#NormalTok(" ");#StringTok("'beh_probs =~ bp.1 + bp.2  + bp.3");],
[#StringTok("              depression =~ d.1 + d.2 + d.3");],
[#StringTok("              anxiety =~ a.1 + a.2 + a.3");],
[#StringTok("              general =~ beh_probs + depression + anxiety'");],
[#NormalTok("sec.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" sec.model, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" data,");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"MLR\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#block[
#Skylighting(([#NormalTok("                   chisq.scaled df.scaled pvalue.scaled rmsea.scaled cfi.scaled");],
[#NormalTok("One Factor             2687.354        27             0        0.202      0.575");],
[#NormalTok("Correlated Factors      171.705        24             0        0.051      0.976");],
[#NormalTok("Second Order            171.705        24             0        0.051      0.976");],
[#NormalTok("Bifactor                     NA        NA            NA           NA         NA");],
[#NormalTok("                    srmr");],
[#NormalTok("One Factor         0.117");],
[#NormalTok("Correlated Factors 0.035");],
[#NormalTok("Second Order       0.035");],
[#NormalTok("Bifactor              NA");],));
]
]
Fit measures for our second-order model are shown above. It is interesting to note that our second-order indices are exactly the same as those we found for the correlated factors model. The reason for this is that for three factors (and only three factors), a correlated factor model and a second-order model fit to the same data are mathematically equivalent. Although the degrees of freedom for each model is the same (df.scaled = 24), each is derived from a slightly different configuration of parameter estimates. Recall that the number of degrees of freedom (df) is defined as \$\$\\small\\text{df} = \\frac{p(p + 1)}{2} - r\$\$ where the first term is the number of unique variances and covariances in our sample covariance matrix, and the second term refers to the number of freely estimated parameters in our model.

Since we use that same data set for both models, the number of unique variances and covariances is \$\$\\small\\text{df} = \\frac{9(9 + 1)}{2} = 45\$\$ For our correlated-factors model, there are 21 freely estimated parameters: 9 factor loadings, 3 factor correlations, and 9 error terms. For our second-model model, there also are 21 freely estimated parameters: 9 factor loadings, 3 regression coefficients linking the second-order factor to the three first-order factors, and 9 error terms. Thus, our degrees of freedom for both models is \$\$\\small\\text{df} = \\frac{9(9 + 1)}{2} - 21 = 24\$\$

Given that the indices are identical to the correlated-factors model, we arrive at the same conclusion we made for that model, the second-order model appears to be a plausible model

We use the standard syntax to call for parameter estimates:

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" sec.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Factor =");#NormalTok(" lhs, ");#AttributeTok("Item =");#NormalTok(" rhs, ");#AttributeTok("Std.all =");#NormalTok(" std.all, ");#AttributeTok("SE =");#NormalTok(" se, ");#AttributeTok("Z =");#NormalTok(" z,");],
[#NormalTok("         ");#StringTok("'p-value'");#NormalTok(" ");#OtherTok("=");#NormalTok(" pvalue)");],));
#block[
#Skylighting(([#NormalTok("       Factor       Item Std.all    SE      Z p.value");],
[#NormalTok("1   beh_probs       bp.1   0.860 0.031 34.891       0");],
[#NormalTok("2   beh_probs       bp.2   0.845 0.027 40.705       0");],
[#NormalTok("3   beh_probs       bp.3   0.677 0.028 32.659       0");],
[#NormalTok("4  depression        d.1   0.794 0.069  8.045       0");],
[#NormalTok("5  depression        d.2   0.679 0.063  8.330       0");],
[#NormalTok("6  depression        d.3   0.602 0.051  7.982       0");],
[#NormalTok("7     anxiety        a.1   0.820 0.037 24.786       0");],
[#NormalTok("8     anxiety        a.2   0.840 0.042 23.080       0");],
[#NormalTok("9     anxiety        a.3   0.541 0.031 20.397       0");],
[#NormalTok("10    general  beh_probs   0.530 0.042 15.013       0");],
[#NormalTok("11    general depression   0.876 0.278  6.516       0");],
[#NormalTok("12    general    anxiety   0.701 0.072 13.745       0");],));
]
]
The factor loadings are the same loadings we saw in the correlated-factors model. We can intepret them the same way --- they represent the correlation between an item and the factor it measures. New information in this table is that the values that represent the direct influence of the general factor on each of the first-order factors are referred to as regression coefficients in this model. In a standardized model these coefficients estimate the standard deviation change in a first-order factor per one standard deviation increase in the second-order factor. In our model, the general factor - depression factor path (.876) shows the strongest relationship which can be interpreted as for every standard deviation increase n the general factor, there is a .876 increase in the depression factor. The other regression can be similarly interpreted. Finally, it is worth noting that the three regression coefficients are statistically significant.

We are also interested in the R2 values for the model. We use the standard syntax to generate those values.

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" sec.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("rsquare =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"r2\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item =");#NormalTok(" lhs, ");#AttributeTok("R2 =");#NormalTok(" est)");],));
#block[
#Skylighting(([#NormalTok("         Item    R2");],
[#NormalTok("1        bp.1 0.740");],
[#NormalTok("2        bp.2 0.714");],
[#NormalTok("3        bp.3 0.458");],
[#NormalTok("4         d.1 0.630");],
[#NormalTok("5         d.2 0.461");],
[#NormalTok("6         d.3 0.362");],
[#NormalTok("7         a.1 0.673");],
[#NormalTok("8         a.2 0.705");],
[#NormalTok("9         a.3 0.293");],
[#NormalTok("10  beh_probs 0.281");],
[#NormalTok("11 depression 0.767");],
[#NormalTok("12    anxiety 0.492");],));
]
]
In the above table, the item R2 values are interpreted in the same way they were interpreted in the correlated-factors section section (they are the same values). What is different here is how we interpret the squared regression coefficients. Squaring each of the standardized regression coefficients gives you the R2 that represents the exact proportion of variance in the first-order factor that is explained or accounted for by the second-order factor. For example,about 77% percent of the variance in depression is account for by the general factor. On the other hand, only 28% of the variance in behavior problems (beh\_probs) is accounted for by the general factor.

=== Bifactor Model
<bifactor-model-2>
Finally, the #emph[lavaan] syntax for the bifactor model is shown below. In the first section, we create a #emph[lavaan] object called #strong[bi.model]. This syntax is a little more complicated in that we need to have each of our items load on two factors --- a #strong[general] factor and a #strong[group] factor to which the item belongs (#strong[beh\_probs], #strong[depression], and #strong[anxiety]). See the bifactor path diagram for a good visual about how this works.

In the second section, we create the object #strong[bi.fit] using the #strong[CFA] function and the same arguments we used for our one-factor, correlated-factors and second-order models. For the #strong[bifactor] analysis, however, we add the #strong[orthogonal = TRUE] argument which indicates that all factors in model should be uncorrelated.

#block[
#Skylighting(([#NormalTok("bi.model ");#OtherTok("<-");#NormalTok(" ");#StringTok("'general =~ bp.1 + bp.2  + bp.3 +");],
[#StringTok("                        d.1 + d.2 + d.3 + ");],
[#StringTok("                        a.1 + a.2 + a.3 ");],
[#StringTok("              beh_probs =~ bp.1 + bp.2  + bp.3");],
[#StringTok("              depression =~ d.1 + d.2 + d.3");],
[#StringTok("              anxiety =~ a.1 + a.2 + a.3'");],
[#NormalTok("bi.fit ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" bi.model, ");],
[#NormalTok("              ");#AttributeTok("data =");#NormalTok(" data,");],
[#NormalTok("              ");#AttributeTok("orthogonal =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"MLR\"");#NormalTok(",");],
[#NormalTok("              ");#AttributeTok("std.lv =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
]
#block[
#block[
#Skylighting(([#NormalTok("                   chisq.scaled df.scaled pvalue.scaled rmsea.scaled cfi.scaled");],
[#NormalTok("One Factor             2687.354        27             0        0.202      0.575");],
[#NormalTok("Correlated Factors      171.705        24             0        0.051      0.976");],
[#NormalTok("Second Order            171.705        24             0        0.051      0.976");],
[#NormalTok("Bifactor                 67.340        18             0        0.034      0.992");],
[#NormalTok("                    srmr");],
[#NormalTok("One Factor         0.117");],
[#NormalTok("Correlated Factors 0.035");],
[#NormalTok("Second Order       0.035");],
[#NormalTok("Bifactor           0.017");],));
]
]
Model fit indices are shown for our bifactor model in the above table. We see that our chi-square p-value is statistically significant, again which is expected given our large sample size. The RMSEA index (.034) and CFI index (.992), and the SRMR index (.017) are all acceptable. We conclude that the bifactor model is plausible.

We use the standard syntax to call for bifactor parameter estimates:

#block[
#Skylighting(([#CommentTok("# Extract all parameters and filter for factor loadings");],
[#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" bi.fit, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("%>%");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Factor =");#NormalTok(" lhs, op, ");#AttributeTok("Item =");#NormalTok(" rhs, ");#AttributeTok("Std.all =");#NormalTok(" std.all, ");#AttributeTok("SE =");#NormalTok(" se, ");#AttributeTok("Z =");#NormalTok(" z,");],
[#NormalTok("         ");#StringTok("'p-value'");#OtherTok("=");#NormalTok("pvalue)");],));
#block[
#Skylighting(([#NormalTok("       Factor op Item Std.all    SE      Z p.value");],
[#NormalTok("1     general =~ bp.1   0.399 0.039 15.277   0.000");],
[#NormalTok("2     general =~ bp.2   0.479 0.039 19.182   0.000");],
[#NormalTok("3     general =~ bp.3   0.410 0.039 16.519   0.000");],
[#NormalTok("4     general =~  d.1   0.685 0.041 24.067   0.000");],
[#NormalTok("5     general =~  d.2   0.624 0.045 22.018   0.000");],
[#NormalTok("6     general =~  d.3   0.548 0.044 17.774   0.000");],
[#NormalTok("7     general =~  a.1   0.552 0.043 19.935   0.000");],
[#NormalTok("8     general =~  a.2   0.572 0.039 23.719   0.000");],
[#NormalTok("9     general =~  a.3   0.489 0.043 18.512   0.000");],
[#NormalTok("10  beh_probs =~ bp.1   0.809 0.032 37.773   0.000");],
[#NormalTok("11  beh_probs =~ bp.2   0.666 0.035 29.835   0.000");],
[#NormalTok("12  beh_probs =~ bp.3   0.532 0.034 24.619   0.000");],
[#NormalTok("13 depression =~  d.1   0.587 0.182  4.657   0.000");],
[#NormalTok("14 depression =~  d.2   0.187 0.114  2.603   0.009");],
[#NormalTok("15 depression =~  d.3   0.205 0.103  2.823   0.005");],
[#NormalTok("16    anxiety =~  a.1   0.621 0.061 15.797   0.000");],
[#NormalTok("17    anxiety =~  a.2   0.614 0.061 16.531   0.000");],
[#NormalTok("18    anxiety =~  a.3   0.260 0.051  8.251   0.000");],));
]
]
Interpreting the above loadings is also a little more involved than it was in prior models. We focus first on the #strong[general-item] loadings. These parameters represent the relationship between an item and the general factor that has had the item-group factor partialled out through the orthogonaliztion of factors. They are standardized estimates that can be interpreted as a correlation between and item and the general factor.

The factor loadings for each group factor are estimated in a similar fashion, that is, they represent relationships from which the general factor and other factors have been partialled out. They are also standardized and. thus, represent the correlation between an item and its factor.

It is often of interest to examine how items load on the general factor and the group factor it is intended to measure. For example, see that the behavior problems loadings on the general factor (bp.1 = .366, bp.2 = .479, and bp.3 = .410) are consistently lower than their loadings on the the beh\_probs factor. Although the difference are modest, this does suggest that the items are better indicators of the group factor than they are of the group factor. Two of the depression items show interesting patterns. They appear to be poor measures of the depression factor (d.2 = .187, d.3 = .205) but measure the general factor reasonably well (d.2 .614, d.3 = .548).

Note: Assessing and interpreting a bifactor model is often quite involved. See the #emph[Bifactor Chapter] for more details about the model and its use.

== Comparing Models
<comparing-models>
In applied measurement research, it is often of interest to compare models. In this section, we illustrate two model comparisons using the #strong[lavTestLRT] function from the #emph[lavaan] package. This function performs a Likelihood Ratio Test (LRT) and provides guidance about which of two models models provides a more statistically efficient explanation of the data (Note: This test is also referred to as a chi-square difference test).

Basically, the LRT test calculates the difference in chi-square values and degrees of freedom of two CFA models to determine if the loss of fit in a more restricted model is statistically significant. The test requires that the models are nested to be valid.

In the two tests that follow, the one-factor model and the correlated factors model are compared to our bifactor model. These tests are possible because each of the models is nested in the bifactor model (#cite(<reise_2012>, form: "prose")).

=== One-factor and Bifactor Model Comparison
<one-factor-and-bifactor-model-comparison>
For this test, the one-factor model is the restricted (nested) model. The reason this is the case is that the one-factor model restricts the group factors to zero or stated differently, it forces all items to load exclusively on a single general factor. The bifactor model relaxes this restriction by allowing items to load onto both a general factor and their respective group factors simultaneously. Because the bifactor model estimates additional parameters (the loadings on the group factors), the one-factor model is considered a more constrained or "restricted" version of the bifactor model.

The syntax for the one-factor vs bifactor model comparison is shown below. The #strong[as.data.frame] function parses the output and provides just the essential information we need. Next, the #strong[lavTestLRT(one.fit, bi.fit)] syntax simply tells #emph[lavaan] to compare the two models.

#block[
#Skylighting(([#FunctionTok("as.data.frame");#NormalTok("(");#FunctionTok("lavTestLRT");#NormalTok("(one.fit, bi.fit))");],));
#block[
#Skylighting(([#NormalTok("        Df      AIC      BIC      Chisq Chisq diff     RMSEA Df diff Pr(>Chisq)");],
[#NormalTok("bi.fit  18 72321.97 72478.22   80.09656         NA        NA      NA         NA");],
[#NormalTok("one.fit 27 75242.27 75346.43 3018.39265   2965.906 0.3675769       9          0");],));
]
]
The output for this model comparison is shown above. Interpreting the output is straightforward - if the difference between models is is statistically significant (#strong[p-value \< .05]), it indicates the less restricted (more complex) model fits the data better than the restricted model. Our obtained p-value indicates that is the case for this comparison, thus we conclude that the bifactor model is the better fitting model.

=== Correlated-factors and Bifactor Comparison
<correlated-factors-and-bifactor-comparison>
In this comparison, the correlated-factors model is the restricted model, while the bifactor model is the less restricted model. The correlated-factors model is considered restricted because it imposes a structural constraint by forcing \
group factors to account for all of the covariances among the indicators, without allowing for a general overarching factor. The bifactor model is less restricted because it estimates parameters for both a general factor and the group factors simultaneously.

#block[
#Skylighting(([#FunctionTok("as.data.frame");#NormalTok("(");#FunctionTok("anova");#NormalTok("(cor.fit, bi.fit))");],));
#block[
#Skylighting(([#NormalTok("        Df      AIC      BIC     Chisq Chisq diff     RMSEA Df diff");],
[#NormalTok("bi.fit  18 72321.97 72478.22  80.09656         NA        NA      NA");],
[#NormalTok("cor.fit 24 72431.80 72553.33 201.92757    107.267 0.0892043       6");],
[#NormalTok("          Pr(>Chisq)");],
[#NormalTok("bi.fit            NA");],
[#NormalTok("cor.fit 7.608666e-21");],));
]
]
The output for this model comparison is shown above. Again, interpreting the output is straightforward - if the difference between models is is statistically significant (#strong[p-value \< .05]), it indicates the less restricted (more complex) model fits the data better than the restricted model. Our obtained p-value indicates that is the case for this comparison, thus we conclude that the bifactor model is the better fitting model.

Note: A second-order - bifactor model comparison is identical to the correlated-factors-bifactor comparison.

== When to Use a CFA Model
<when-to-use-a-cfa-model>
In this section, we make some brief comments about how you might choose a particular model for a study.

+ One-Factor (Unidimensional) Model: This model is useful When your theory suggests that all observed variables (items) measure a single, cohesive latent construct. This situation is quite common in applied social work measurement studies. For example, a school social work measurement researcher might be interested in the construct school climate and would develop and test a set of items that measure climate.

+ Correlated-factors Model: You might choose this model when your intent is to measure multiple distinct but related subscales and you want to model the covariance between them freely without forcing a hierarchy. To continue with the school social work measurement example, a researcher might be interested in assessing the correlation between school connectedness, academic rigor, and teacher support in a school needs assessment survey.

+ Second-order Model: This model is useful When you have multiple distinct first-order subscales that are so highly correlated they suggest a single, overarching construct is driving those relationships. In this model, the covariance among the lower-order factors is fully explained by the higher-order factor. In our running example, we might find that our school connectedness, academic rigor, and teacher support factors are all so highly correlated that we need to test for a second-order, call it school climate, that is driving the first-order factor correlations.

+ Bifactor Model: Finally, the bifactor model is very useful when you want to test a model where all items load onto one general construct and also load on group factors at the same time. As we noted, the general factor and the group factors are set to be statistically independent, allowing you to see how much unique item variance the group explains beyond the general factor. To continue our example, we could use a bifactor model to test the viability of model that includes a general factor we could call school climate and the three group factors called school connectedness, academic rigor, and teacher support eaxh of which explains variance over and above the group factor.

= CFA and IRT --- Complementary Approaches
<cfa-and-irt-complementary-approaches>
= Introduction
<introduction-11>
This vignette describes how item response theory (IRT) modeling can be used in conjunction with confirmatory factor analysis (CFA) to fully evaluate the quality of scales with dichotomous and polytomous (ordinal) items. As we have illustrated in other vignettes, CFA and IRT are sophisticated methods for examining scale quality. Each framework contributes unique information about item and scale quality that can help to build the argument for the validity of scale scores and their use in research and practice. This vignette is based on an article describing how CFA and IRT can be used in a complementary way to assess a scale @bean_bowen_2021.

Because we have covered the #emph[CFA] and #emph[IRT] modeling frameworks in some detail in prior vignettes, we omit technical details about them here. Further, readers are encourage to look over the #cite(<bean_bowen_2021>, form: "prose") article to examine specifics about what we found in this analysis.

= The Scale and Data
<the-scale-and-data>
The Social Isolation Scale on the ESSP for Children has five items:

+ Do you ever wish you could run away from home?
+ Do you ever feel nobody cares about you?
+ Do you ever feel like you don't know what to do?
+ Do you ever feel all alone?
+ Do you ever feel no one listens to you?

Response options for the items are #emph[No, never] (1), #emph[Yes, sometimes] (2), and #emph[Yes, often] (3).

Data used in the study were collected from 1,172 third through fifth grade students in 13 schools in four districts in a southeastern state.

== Preliminaries: Load Packages and Data Files
<preliminaries-load-packages-and-data-files-1>
=== Load Packages
<load-packages-1>
We use the #emph[lavaan] package @rosseel_2012, the #emph[dplyr] package @dplyr_2023, the #emph[tidyr] package @tidyr_2024, the #emph[knitr] package @xie_2025, and the #emph[mirt] package @chalmers_2012 for the analysis.

#block[
#Skylighting(([#FunctionTok("library");#NormalTok("(lavaan)");],
[#FunctionTok("library");#NormalTok("(semTools)");],
[#FunctionTok("library");#NormalTok("(dplyr) ");],
[#FunctionTok("library");#NormalTok("(tidyr)");],
[#FunctionTok("library");#NormalTok("(knitr)");],
[#FunctionTok("library");#NormalTok("(mirt)");],));
]
=== Load and Assess the Data
<load-and-assess-the-data>
Our data file is in a comma separated values (.csv) format and is loaded with the #strong[read.csv] function. The #strong[file = "isolation.csv"] argument designates the data file to use, the #strong["header = TRUE"] argument indicates that item names are in the first row, and the #strong[sep = ","] argument indicates that data values are separated by a comma (we know this already since it is a .csv file).

#block[
#Skylighting(([#NormalTok("isolation ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("read.csv");#NormalTok("(");#AttributeTok("file =");#NormalTok(" ");#StringTok("\"isolation.csv\"");#NormalTok(", ");],
[#NormalTok("                      ");#AttributeTok("header =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("                      ");#AttributeTok("sep =");#NormalTok(" ");#StringTok("\",\"");#NormalTok(")");],));
]
Once the data file is loaded, we use the R #emph[apply] function to do a quick look at response frequencies. This examination will tell us if we have sufficient numbers of responses in each category to continue with the analysis. The arguments for this are as follows: #strong[X = SCS] designates the data file, #strong[MARGIN = 2] indicates we want a column summary, and #strong[FUN = table] indicates we want results to be displayed in a table.

#block[
#Skylighting(([#FunctionTok("apply");#NormalTok("(");#AttributeTok("X =");#NormalTok(" isolation, ");],
[#NormalTok("      ");#AttributeTok("MARGIN =");#NormalTok(" ");#DecValTok("2");#NormalTok(", ");],
[#NormalTok("      ");#AttributeTok("FUN =");#NormalTok(" table)");],));
#block[
#Skylighting(([#NormalTok("  Item.1 Item.2 Item.3 Item.4 Item.5");],
[#NormalTok("1    433    330    165    278    314");],
[#NormalTok("2    156    229    373    253    246");],
[#NormalTok("3     37     67     88     95     66");],));
]
]
It looks like there is a sufficient number of respondents in each category. Note there is no firm rule about what constitutes 'a sufficient number' but if you have frequncies of, say, less than 20 you should probably merge categories through a recode.

= Confirmatory Factor Analysis
<confirmatory-factor-analysis-1>
== Specify and Assess the CFA Model
<specify-and-assess-the-cfa-model>
The #emph[lavaan] CFA syntax is straightforward. First, we define our model then specify that model in the #emph[cfa] function. The #emph[model syntax] is shown below. In the syntax, we use the standard #strong[\<-] operator to create the create a #strong[scale.model] object that we use in the #emph[cfa] function (Note: you can give it any name you want).

#block[
#Skylighting(([#NormalTok("scale.model ");#OtherTok("<-");#NormalTok(" ");#StringTok("'iso =~ Item.1 + Item.2 + Item.3 + Item.4 + Item.5'");],));
]
Next, we call the #emph[cfa] function and use the following arguments:

- #strong[model = scale.model] links the #emph[model syntax]
- #strong[data = isolation.csv] specifies the data file to be used
- #strong[estimator = “WSLMV] specifies a Weighted least square means and variances (WLSMV) fitting function
- #strong[ordered = TRUE] specifies all variable as ordinal
- #strong[mimic = "MPlus"] ask #emph[lavaan] to mimic MPlus by using the computational procedures used in the MPlus program and produces output similar to that generated in MPlus.

#block[
#Skylighting(([#NormalTok("fit.mod ");#OtherTok("<-");#NormalTok(" ");#FunctionTok("cfa");#NormalTok("(");#AttributeTok("model =");#NormalTok(" scale.model, ");],
[#NormalTok("               ");#AttributeTok("data =");#NormalTok(" isolation, ");],
[#NormalTok("               ");#AttributeTok("estimator =");#NormalTok(" ");#StringTok("\"WLSMV\"");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("ordered =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("               ");#AttributeTok("mimic =");#NormalTok(" ");#StringTok("\"MPlus\"");#NormalTok(")");],));
]
== Model Fit
<model-fit-3>
Researchers using CFA typically examine model fit statistics before proceeding to interpret parameter estimates. The null hypothesis in a CFA analysis is that the matrix implied or reproduced by the data and specified model is statistically the same as the input or analysis matrix. In our study, overall ”fit” refers to how well the specified model is able to reproduce the original polychoric correlation analysis matrix. Contrary to usual hypothesis testing, we hope to #emph[retain] the null hypothesis that the two matrices are statistically the same. It is worth mentioning that the following analysis used #emph[robust] methods which are usually required for ordinal data.

We start by assessing model fit with a chi-square test obtained from #emph[lavaan] output as follows:

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(fit.mod, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"chisq.scaled\"");#NormalTok(", ");#StringTok("\"df\"");#NormalTok(", ");#StringTok("\"pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok(" chisq.scaled            df pvalue.scaled ");],
[#NormalTok("        8.424         5.000         0.134 ");],));
]
]
The scaled (robust) chi-square for our model was #emph[X#super[2]\(df)] = 441.90(14), which was statistically significant at the p \<= .05 level. In null hypothesis testing terms, we rejected the null hypothesis of no difference between the implied and actual polychoric correlation matrices and concluded there was a difference. While this conclusion is contrary to what we hoped would be accurately reproduced correlations, we know that chi-square is sensitive to sample size and that, given a large sample, even small departures will be significant.

The root mean square error of approximation (RMSEA) is a popular measure of the discrepancy between the model-based and observed correlation matrices. It makes adjustments based on model complexity (parsimony-adjusted) and has a known sampling distribution so it is possible to compute confidence intervals. We obtained scaled RMSEA values from #emph[lavaan] output as follows:

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(fit.mod, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"rmsea.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.ci.lower.scaled\"");#NormalTok(", ");],
[#NormalTok("                       ");#StringTok("\"rmsea.ci.upper.scaled\"");#NormalTok(", ");#StringTok("\"rmsea.pvalue.scaled\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("         rmsea.scaled rmsea.ci.lower.scaled rmsea.ci.upper.scaled ");],
[#NormalTok("                0.033                 0.000                 0.071 ");],
[#NormalTok("  rmsea.pvalue.scaled ");],
[#NormalTok("                0.728 ");],));
]
]
Various interpretation RMSEA guidelines have been put forth --- for this example we used an RMSEA \<= .05 as the cutoff for close fit; RMSEA = .05 -- .08 as reasonable fit; RMSEA \>= .10 as poor fit. Based on the obtained RMSEA point estimate = .096 and the 90% CI \[.089, .104\], we concluded that the model had an medicore fit.

We used two additional popular fit measures --- the Comparative Fit Index (CFI) and the standardized root mean square residual (SRMR) --- to assess model adequacy. The CFI is a member of a family of incremental fit indexes that compare your model to a restricted baseline model. As the name implies, the srmr is based on the actual differences (discrepancies) between the model-based correlations and the actual correlations. We obtained scaled CFI and srmr values from #emph[lavaan] as follows:

#block[
#Skylighting(([#FunctionTok("fitMeasures");#NormalTok("(fit.mod, ");#FunctionTok("c");#NormalTok("(");#StringTok("\"cfi.scaled\"");#NormalTok(", ");#StringTok("\"srmr\"");#NormalTok("))");],));
#block[
#Skylighting(([#NormalTok("cfi.scaled       srmr ");],
[#NormalTok("     0.997      0.022 ");],));
]
]
Various interpretation guidelines for these measures also have been put forth. For this example, we used CFI \>= .95 and srmr \<= .08 as our threshold values. Based on the thresholds, we concluded that the obtained CFI.scaled value = .99 and srmr = .037 both offered further evidence that our model was plausible.

Finally, it is worthwhile to look at correlation residuals. These pairwise coefficients provide detail about possible locations of model misfit. We obtained residuals from #emph[lavaan] output as follows:

#block[
#Skylighting(([#FunctionTok("residuals");#NormalTok("(fit.mod)");#SpecialCharTok("$");#NormalTok("cov");],));
#block[
#Skylighting(([#NormalTok("       Item.1 Item.2 Item.3 Item.4 Item.5");],
[#NormalTok("Item.1  0.000                            ");],
[#NormalTok("Item.2  0.032  0.000                     ");],
[#NormalTok("Item.3 -0.032  0.034  0.000              ");],
[#NormalTok("Item.4  0.014 -0.041 -0.001  0.000       ");],
[#NormalTok("Item.5 -0.031 -0.003 -0.015  0.027  0.000");],));
]
]
Using a suggested threshold of .10 to flag problematic coefficients @maydeau_2017, there does not appear to be any substantive problems in the model based on residual coefficients.

== Factor Parameter Estimates (Loadings)
<factor-parameter-estimates-loadings>
Based on the various fit measures, we concluded that our model was plausible. Given the acceptable model, we moved to an examination of various item parameter estimates. We obtained the unstandardized estimates from #emph[lavaan] output as follows:

#block[
#block[
#Skylighting(([#NormalTok("    Item Estimate    SE      Z p.value ci.lower ci.upper");],
[#NormalTok("1 Item.1    1.000 0.000     NA      NA    1.000    1.000");],
[#NormalTok("2 Item.2    1.195 0.076 15.659       0    1.046    1.345");],
[#NormalTok("3 Item.3    0.935 0.072 12.954       0    0.793    1.076");],
[#NormalTok("4 Item.4    1.132 0.075 15.158       0    0.986    1.279");],
[#NormalTok("5 Item.5    1.189 0.080 14.960       0    1.034    1.345");],));
]
]
The standardized loadings….

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(fit.mod, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"=~\"");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item=");#NormalTok("rhs, ");#AttributeTok("Beta=");#NormalTok("std.all, ");#AttributeTok("SE=");#NormalTok("se, ");#AttributeTok("Z=");#NormalTok("z, ");#StringTok("'p-value'");#OtherTok("=");#NormalTok("pvalue)");],));
#block[
#Skylighting(([#NormalTok("    Item  Beta    SE      Z p.value");],
[#NormalTok("1 Item.1 0.651 0.000     NA      NA");],
[#NormalTok("2 Item.2 0.778 0.076 15.659       0");],
[#NormalTok("3 Item.3 0.608 0.072 12.954       0");],
[#NormalTok("4 Item.4 0.737 0.075 15.158       0");],
[#NormalTok("5 Item.5 0.774 0.080 14.960       0");],));
]
]
This output presents the standardized factor loadings and their standard errors for the six items on the academic motivation latent variable. These results support the conclusion that the scale is unidimensional. The loadings ranged from .71 to .91, indicating that the magnitude of the relationships of items to the factor were adequate (although there are no strict cutoffs for acceptable loadings). Loadings provide useful information to a researcher; they indicate how much scores on an item change with a one-unit change in the latent factor. Items with higher loadings are more sensitive to changes in levels of the latent construct the items measure and play a larger role in defining the construct than items will lower loadings.

== R#super[2]
<r2>
Related to factor loadings are the item R#super[2]s, also called squared multiple correlations or SMCs. R#super[2]s are the squared standardized loadings of items; they indicate the percentage of variance of each item that is explained by the academic motivation factor. The higher the percentage of variance of an item that is explained by the factor, the better the item is at measuring the factor. We obtained the R#super[2] coefficients from #emph[lavaan] output as follows:

#block[
#Skylighting(([#FunctionTok("parameterEstimates");#NormalTok("(");#AttributeTok("object =");#NormalTok(" fit.mod, ");#AttributeTok("standardized =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");#AttributeTok("rsquare =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("filter");#NormalTok("(op ");#SpecialCharTok("==");#NormalTok(" ");#StringTok("\"r2\"");#NormalTok(") ");#SpecialCharTok("|>");#NormalTok(" ");],
[#NormalTok("  ");#FunctionTok("select");#NormalTok("(");#AttributeTok("Item =");#NormalTok(" rhs, ");#AttributeTok("R2 =");#NormalTok(" est)");],));
#block[
#Skylighting(([#NormalTok("    Item    R2");],
[#NormalTok("1 Item.1 0.423");],
[#NormalTok("2 Item.2 0.605");],
[#NormalTok("3 Item.3 0.370");],
[#NormalTok("4 Item.4 0.543");],
[#NormalTok("5 Item.5 0.599");],));
]
]
The values presented range from .50 to .83. There is no strict cutoff for acceptable R#super[2]s, but over .50 is desirable and higher is better. The percent of unexplained variance (error, unique, or residual variance) is the complement of the R#super[2], that is, explained and unexplained variance of an item add up to 100% of its observed variance.

= Item Response Theory
<item-response-theory-1>
== Fit the Graded Response Model
<fit-the-graded-response-model>
Using the #emph[mirt] function, We define a graded response model and fit a full information maximum likelihood fitting function. We also request fit indexes from the M2 family of GRM limited information indexes.

#block[
#Skylighting(([#NormalTok("mod1 ");#OtherTok("<-");#NormalTok(" (");#FunctionTok("mirt");#NormalTok("(");#AttributeTok("data =");#NormalTok(" isolation, ");],
[#NormalTok("              ");#AttributeTok("model =");#NormalTok(" ");#DecValTok("1");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("verbose =");#NormalTok(" ");#ConstantTok("FALSE");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("itemtype =");#NormalTok(" ");#StringTok("'graded'");#NormalTok(", ");],
[#NormalTok("              ");#AttributeTok("SE =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok("))");],));
]
=== Assess the Model
<assess-the-model>
#block[
#Skylighting(([#FunctionTok("options");#NormalTok("(");#AttributeTok("digits =");#NormalTok(" ");#DecValTok("3");#NormalTok(")");],
[#FunctionTok("M2");#NormalTok("(");#AttributeTok("obj =");#NormalTok(" mod1, ");],
[#NormalTok("   ");#AttributeTok("type =");#NormalTok(" ");#StringTok("\"C2\"");#NormalTok(") ");],));
#block[
#Skylighting(([#NormalTok("        M2 df     p RMSEA RMSEA_5 RMSEA_95 SRMSR   TLI   CFI");],
[#NormalTok("stats 7.99  5 0.157 0.031       0    0.069  0.03 0.993 0.997");],));
]
]
Using various recommended interpretation frameworks for fit indexes, we conclude we have a plausible GRM.

=== Assess Item fit
<assess-item-fit>
We check the fit of each item:

#block[
#Skylighting(([#FunctionTok("itemfit");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1)");],));
#block[
#Skylighting(([#NormalTok("    item  S_X2 df.S_X2 RMSEA.S_X2 p.S_X2");],
[#NormalTok("1 Item.1 30.77      10      0.058  0.001");],
[#NormalTok("2 Item.2 16.35       8      0.041  0.038");],
[#NormalTok("3 Item.3 11.12       9      0.019  0.267");],
[#NormalTok("4 Item.4 11.94       9      0.023  0.217");],
[#NormalTok("5 Item.5  6.97       8      0.000  0.540");],));
]
]
Based on RMSEA values, items seem to have a good fit.

== IRT Item Parameters
<irt-item-parameters>
IRT item parameters are shown below ----- a-parameters are referred to as slope or discrimination parameters and are measures of the strength of the relationship between a item and the latent variable; b-parameters are referred to as location parameters and are interpreted as the point on theta where a respondent has a .5 probability of responding to a category or higher.

#block[
#Skylighting(([#FunctionTok("coef");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("IRTpars =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("simplify =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(")");],));
#block[
#Skylighting(([#NormalTok("$items");],
[#NormalTok("          a     b1   b2");],
[#NormalTok("Item.1 1.59  0.728 2.30");],
[#NormalTok("Item.2 2.24  0.115 1.57");],
[#NormalTok("Item.3 1.39 -0.995 1.71");],
[#NormalTok("Item.4 1.92 -0.169 1.38");],
[#NormalTok("Item.5 2.25  0.025 1.57");],
[],
[#NormalTok("$means");],
[#NormalTok("F1 ");],
[#NormalTok(" 0 ");],
[],
[#NormalTok("$cov");],
[#NormalTok("   F1");],
[#NormalTok("F1  1");],));
]
]
Factor analysis parameters are shown next --- F1 parameters are factor loadings and can be interpreted as a strength of the relationship between an item and the latent variable; h2 parameters are squared values of factor loadings and represent variance accounted for in an item by the latent trait.

=== Factor Analysis Item Parameters
<factor-analysis-item-parameters>
#block[
#Skylighting(([#FunctionTok("summary");#NormalTok("(");#AttributeTok("object =");#NormalTok(" mod1)");],));
#block[
#Skylighting(([#NormalTok("          F1    h2");],
[#NormalTok("Item.1 0.682 0.466");],
[#NormalTok("Item.2 0.796 0.634");],
[#NormalTok("Item.3 0.631 0.399");],
[#NormalTok("Item.4 0.749 0.561");],
[#NormalTok("Item.5 0.798 0.636");],
[],
[#NormalTok("       SE.F1");],
[#NormalTok("Item.1 0.042");],
[#NormalTok("Item.2 0.031");],
[#NormalTok("Item.3 0.039");],
[#NormalTok("Item.4 0.033");],
[#NormalTok("Item.5 0.031");],
[],
[#NormalTok("SS loadings:  2.7 ");],
[#NormalTok("Proportion Var:  0.539 ");],
[],
[#NormalTok("Factor correlations: ");],
[],
[#NormalTok("   F1");],
[#NormalTok("F1  1");],));
]
]
== IRT Plots
<irt-plots>
A strength of IRT is the ability to examine item and scale characteristics using various plots. Graphs are particularly helpful in determining how items and the scale operate along the isolation continuum of scores (theta).

=== Category Characteristic Curves
<category-characteristic-curves-1>
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'trace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("auto.key=");#FunctionTok("list");#NormalTok("(");#AttributeTok("columns=");#DecValTok("3");#NormalTok(", ");#AttributeTok("space =");#NormalTok(" ");#StringTok("'top'");#NormalTok(", ");#AttributeTok("cex =");#NormalTok(" .");#DecValTok("8");#NormalTok("),");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("4");#NormalTok(", ");#DecValTok("4");#NormalTok("), ");],
[#NormalTok("     ");#AttributeTok("main=");#StringTok("\"\"");#NormalTok(")");],));
#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-18-1.svg"))

The trace lines show how the probability of responding to a category for an item rises and then falls as theta increases.

=== Item Information Curves
<item-information-curves-2>
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infotrace'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("facet_items =");#ConstantTok("TRUE");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("as.table =");#NormalTok(" ");#ConstantTok("TRUE");#NormalTok(",");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("4");#NormalTok(", ");#DecValTok("4");#NormalTok("), ");],
[#NormalTok("     ");#AttributeTok("main=");#StringTok("\"\"");#NormalTok(")");],));
#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-19-1.svg"))

Information is a statistical concept that measures the strength of the relationship between an item and the latent trait. Higher a-parameters indicate higher information.

=== Scale Information and Standard Errors
<scale-information-and-standard-errors>
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'infoSE'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("4");#NormalTok(",");#DecValTok("4");#NormalTok("),");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"\"");#NormalTok(")");],));
#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-20-1.svg"))

Item information can be summed to form a test (scale) information function where higher values indicate a stronger relationship between the scale and the latent trait. Conditional standard errors are measures of the precision of score estimates. Information and standard errors are mathematically related with higher information values giving rise to smaller standard errors.

=== Conditional Reliability
<conditional-reliability-2>
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'rxx'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("4");#NormalTok(",");#DecValTok("4");#NormalTok("), ");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"\"");#NormalTok(")");],));
#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-21-1.svg"))

Conditional reliability, information, and standard errors also are mathematically related with higher information and lower standard errors giving rise to higher conditional reliability.

=== expected test (scale) scores
<expected-test-scale-scores>
#Skylighting(([#FunctionTok("plot");#NormalTok("(");#AttributeTok("x =");#NormalTok(" mod1, ");],
[#NormalTok("     ");#AttributeTok("type =");#NormalTok(" ");#StringTok("'score'");#NormalTok(", ");],
[#NormalTok("     ");#AttributeTok("theta_lim =");#NormalTok(" ");#FunctionTok("c");#NormalTok("(");#SpecialCharTok("-");#DecValTok("4");#NormalTok(",");#DecValTok("4");#NormalTok("), ");],
[#NormalTok("     ");#AttributeTok("main =");#NormalTok(" ");#StringTok("\"\"");#NormalTok(")");],));
#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-22-1.svg"))

This plot shows the relationship between estimated theta scores and estimated true scores. These estimated true scores are model-based meaning that they are generated using item parameters and are expressed in the original scale metric.

#align(center)[#box(image("CFA_IRT_files/figure-typst/unnamed-chunk-23-1.svg"))]
= Take Aways
<take-aways>
As we noted above, the purpose of this vignette is to describe how item response theory (IRT) modeling can be used in conjunction with confirmatory factor analysis (CFA) to fully evaluate the quality of scales with dichotomous and polytomous (ordinal) items. CFA and IRT are sophisticated methods for examining scale quality. Each contributes unique information about item and scale quality that builds the argument for the validity of scale scores and their use in research and practice.

#set bibliography(style: "apa.csl")

#bibliography(("references.bib","packages.bib"))

