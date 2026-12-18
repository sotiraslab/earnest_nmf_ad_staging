
# === Imports ======

library(colormap)
library(DescTools)
library(dplyr)
library(ggplot2)
library(ggsignif)
library(stringr)
library(this.path)
library(tibble)
library(tidyr)

# === Setup ======
ROOT.OUTPUT <- '~/Desktop/atstaging'
path.master <- file.path(ROOT.OUTPUT, 'filesForR', 'master_with_nps.csv')
path.braak <- file.path(ROOT.OUTPUT, 'filesForR', 'braak_wscores.csv')

colors <- c(
  'Control' = 'gray',
  'S1' = '#db2b39',
  'S2' = '#053c5e',
  'S3' = '#f3a712' 
)

control.name <- 'Control'

odir <- file.path(ROOT.OUTPUT, 'plots', 'sustain', 'cross_sectional_associations')
dir.create(odir, showWarnings = F)

# === Load ANOVA helper funcs ======

path.anova <- '../../rsource/anova.R'
source(path.anova)

path.barplot <- '../../rsource/stacked_barplot.R'
source(path.barplot)

# === Load data (with training as a factor) ======

master <- read.csv(path.master) %>%
  mutate(Subtype = TrainingMLSubtype,
         Stage = as.factor(TrainingMLStage))

training <- master %>%
  filter(
    Split == 'TrainingBaseline',
    ControlForStaging == "False",
    TrainingMLStage != 0,
    TrainingSubtypeValid ==1
  )

validation <- master %>%
  filter(
    Split == 'ValidationBaseline',
    ControlForStaging == "False",
    TrainingMLStage != 0,
    TrainingSubtypeValid ==1
  )

# === Stacked barplot of stages =======

stacked.barplot(training, xcol = 'Subtype', ycol='Stage', colors = colormap('YIOrRd', nshades = 11, reverse = T))

# ==== Chi-squared comparing stage membership across groups =====

stages <- sort(unique(training$Stage))
chi.results <- matrix(NA, nrow = length(stages), ncol = )

result.rows <- vector(mode = 'list', length = length(stages))

for (i in 1:length(stages)) {
  stage <- stages[i]
  subtype.vector <- training$Subtype
  stage.vector <- ifelse(training$Stage == stage, 'present', 'absent')
  test <- chisq.test(subtype.vector, stage.vector)
  
  result.rows[[i]] <- list(
    Stage = stage,
    PS1 = sum(subtype.vector == 'S1' & stage.vector == 'present') / sum(subtype.vector == 'S1'),
    PS2 = sum(subtype.vector == 'S2' & stage.vector == 'present') / sum(subtype.vector == 'S2'),
    PS3 = sum(subtype.vector == 'S3' & stage.vector == 'present') / sum(subtype.vector == 'S3'),
    chi2 = test$statistic,
    df = test$parameter,
    p = test$p.value
  )
}

chi.results <- bind_rows(result.rows) %>%
  mutate(
    p_adj = p.adjust(p, method = 'fdr'),
    annotation = cut(p_adj,
                     breaks = c(0, 0.001, 0.01, 0.05, Inf),
                     labels = c('***', "**", "*", "n.s."),
                     include.lowest = T)
  )

# === Reload data (with training as a number) ======

master <- read.csv(path.master) %>%
  mutate(Subtype = TrainingMLSubtype,
         Stage = TrainingMLStage)

training <- master %>%
  filter(
    Split == 'TrainingBaseline',
    ControlForStaging == "False",
    TrainingMLStage != 0,
    TrainingSubtypeValid ==1
  )

validation <- master %>%
  filter(
    Split == 'ValidationBaseline',
    ControlForStaging == "False",
    TrainingMLStage != 0,
    TrainingSubtypeValid ==1
  )

# === Compare stages across subtypes with Kruskal-Wallis ====

kw <- kruskal.test(Stage ~ Subtype, data = training)
dunn <- DunnTest(training$Stage, g=training$Subtype)

p.annotation <- function(p, text=T, stars=T) {
  stars.labels <- c('***', "**", "*", "")
  text.labels <- c('<0.001', "<0.01", "<0.05", "n.s.")
  
  labels <- rep('', 4)
  if (text) {
    labels <-str_c(labels, text.labels)
  }
  if (stars) {
    labels <- str_c(labels, stars.labels)
  }
  
  
  annot <- cut(p,
               breaks = c(0, 0.001, 0.01, 0.05, Inf),
               labels = labels,
               include.lowest = T)
  annot <- as.character(annot)
  return (annot)
}

ggplot(training, aes(x = Subtype, y = Stage, fill = Subtype)) + 
  geom_boxplot() +
  theme_bw() +
  geom_signif(
    # Only draw bars between these specific pairs
    comparisons = list(
      c("S1", "S2"),
      c("S1", "S3"),
      c("S2", "S3")
    ),
    annotations = p.annotation(dunn[[1]][, 'pval'], text = F),
    map_signif_level = TRUE, # Shows asterisks instead of raw p-values
    step_increase = 0.08     # Prevents brackets from overlapping
  )


