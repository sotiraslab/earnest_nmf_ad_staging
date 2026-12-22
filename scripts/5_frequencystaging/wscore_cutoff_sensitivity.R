
# NOTE: This script follows analysis/code from my previous work
# https://github.com/sotiraslab/earnest_nmf_tau_staging/blob/main/supplement/figCutoffSensitivity/adni_ordering_sensitivity.R
# Earnest et al. (2024) Alzheimer's & Dementia

# imports ======
library(colormap)
library(dplyr)
library(ggplot2)
library(gtools)
library(mclust)
library(stringr)
library(tibble)
library(tidyr)

# Set paths ======
PATH.MASTER <- '~/Desktop/atstaging/filesForR/master_with_nps.csv'
PATH.SCRIPT.STAGING <- '../../rsource/assign_stages.R'
source(PATH.SCRIPT.STAGING)

# read =====
master <- read.csv(PATH.MASTER)

training <- master %>% filter(
  Split == 'TrainingBaseline',
  ControlForStaging == 'False'
)


wscores <- training%>%
  select(matches('PTC|PAC.*') & matches('.*WScore'))
colnames(wscores) <- str_replace_all(colnames(wscores), 'WScore', '')

# cutoffs to assess =====

cutoffs <- seq(2.0, 3.0, .05)

# plot 1: positivity by cutoffs =====

regional_positivity <- function(data, cutoff) {
  thr <- ifelse(data >= cutoff, 1, 0)
  return (colSums(thr))
}

training.order <- sort(regional_positivity(wscores, 2.5), decreasing = T)

values <- sapply(cutoffs, function(x) regional_positivity(wscores, x))
colnames(values) <- cutoffs
plot.data <- values %>%
  as.data.frame() %>%
  rownames_to_column('Region') %>%
  pivot_longer(-Region, names_to = 'threshold', values_to = 'npos') %>%
  mutate(Region = factor(Region, levels=names(training.order)),
         threshold = as.numeric(threshold))

colors = c(colormap('winter', nshades = 4, reverse = T),
           colormap('autumn', nshades=7, reverse = T))

ggplot(data=plot.data, aes(x=threshold, y=npos, group=Region, color=Region, linetype=Region)) +
  geom_line(linewidth=1) +
  geom_point() + 
  theme_light() +
  ylab('Positivity') +
  xlab('Cutoff (W-score)') +
  theme(text = element_text(size=15),
        legend.position = 'bottom') +
  guides(color = guide_legend(nrow=3)) +
  scale_color_manual(values = colors)


# plot 2: heatmap of ordering ========

regional_ranks <- function(data, cutoff) {
  thr <- ifelse(data >= cutoff, 1, 0)
  npos <- colSums(thr)
  ranks <- rank(-npos, ties.method = 'min')
  return (ranks)
}

values <- sapply(cutoffs, function(x) regional_ranks(wscores, x))
colnames(values) <- cutoffs
plot.data <- values %>%
  as.data.frame() %>%
  rownames_to_column('Region') %>%
  pivot_longer(-Region, names_to = 'threshold', values_to = 'Rank') %>%
  mutate(Region = factor(Region, levels=names(training.order) %>% rev()),
         Rank = factor(Rank))

# colors = c(colormap('winter', nshades = 4, reverse = T),
#            colormap('autumn', nshades=7, reverse = T))

colors = colormap('plasma', nshades = 11, reverse = T)

ggplot(data = plot.data, aes(x = threshold, y = Region, fill = Rank)) +
  geom_tile(color='black') +
  theme_light() +
  coord_equal() +
  scale_y_discrete(expand = c(0, 0)) +
  scale_x_discrete(expand = c(0, 0),
                   breaks = seq(2, 3, .1)) +
  scale_fill_manual(values=colors) +
  xlab('Cutoff (W-score)')
# ggsave('wscore_order_heatmap.png', width = 8, height = 3, units = 'in')
# rerun staging  =====

bootstrap.staging <- function(binary.df, N=5000, seed=NULL) {
  observed.pos <- colSums(binary.df)
  order.regions <- names(sort(observed.pos, decreasing = T))
  
  comparisons <- t(combn(order.regions, 2))
  colnames(comparisons) <- c('A', 'B')
  n.compare <- nrow(comparisons)
  
  
  
  observed.diffs <- as.data.frame(comparisons)
  observed.diffs$Diff <- NA
  for (i in 1:nrow(observed.diffs)) {
    a <- observed.diffs[i, 'A']
    b <- observed.diffs[i, 'B']
    observed.diffs[i, 'Diff'] <- observed.pos[a] - observed.pos[b]
  }
  
  if (! is.null(seed)) {
    set.seed(42)
  }
  
  # Create holder for nulls for all comparisons
  nulls <- matrix(data = NA, nrow = n.compare, ncol = N)
  
  # run
  for (n in 1:N) {
    idx <- sample(1:nrow(binary.df), size = nrow(binary.df), replace = T)
    boot <- binary.df[idx, ]
    boot.pos <- colSums(boot)
    null.pos <- boot.pos - observed.pos
    
    for (i in 1:nrow(comparisons)) {
      a <- comparisons[i, 'A']
      b <- comparisons[i, 'B']
      nulls[i, n] <- null.pos[a] - null.pos[b]
    }
  }
  
  observed.diffs$p <- rowMeans(nulls >= observed.diffs$Diff)
  observed.diffs$p.corrected <- p.adjust(observed.diffs$p, method = 'fdr')
  observed.diffs$log.p.corrected <- -log10(observed.diffs$p.corrected)
  
  # automatically infer stages
  # this should be double checked against the graph/differences
  # but works with many cases I have seen
  first.rows <- observed.diffs %>% group_by(A) %>% filter(row_number()==1) %>% ungroup()
  regions.differ <- first.rows$p.corrected < 0.05
  
  stages <- rep(1, nrow(first.rows) + 1)
  stages[2:length(stages)] <- stages[2:length(stages)] + cumsum(regions.differ)
  names(stages) <- order.regions
  
  # return stuff
  output <- list(
    data = observed.diffs,
    stages = stages,
    plot.data = plot.data
  )
  
  return(output)
}

# Test that this returns the original staging
# as this is not running the exact same code,
# although should be logically equivalent
binary.df <- as.data.frame(sapply(wscores, function (x) ifelse(x > 2.5, 1, 0)))
og.staging <- bootstrap.staging(binary.df = binary.df, N = 5000, seed=42)
# rerun staging @ different cutoffs  =====

pipeline <- function(wscores, cutoff) {
  print(cutoff)
  binary.df <- as.data.frame(ifelse(wscores >= cutoff, 1, 0))
  output <- bootstrap.staging(binary.df, N=5000, seed=42)
  return (output$stages)
}

stages.by.wcutoff <- sapply(cutoffs, function(x) pipeline(wscores, x))

# plot stage assignments under different cutoffs ======

# heatmap data
colnames(stages.by.wcutoff) <- cutoffs
plot.data <- stages.by.wcutoff %>%
  as.data.frame() %>%
  mutate(Region = names(training.order)) %>%
  pivot_longer(-Region, names_to = 'threshold', values_to = 'Stage') %>%
  mutate(Region = factor(Region, levels=rev(names(training.order))),
         Stage = factor(Stage))
# draw

ggplot(data = plot.data, aes(x = threshold, y = Region, fill = Stage)) +
  geom_tile(color='black') +
  theme_light() +
  coord_equal() +
  scale_y_discrete(expand = c(0, 0)) +
  scale_x_discrete(expand = c(0, 0),
                   breaks = seq(2, 3, .1)) +
  # scale_fill_manual(values=colors) +
  xlab('Cutoff (W-score)')

# ARI analysis =====

# Manually define the staging models 
# indicated by the staging sensitivty above

w2.5 <- c(1, 1, 2, 2, 3, 4, 4, 5, 6, 6, 6)
w2.0 <- c(1, 2, 3, 4, 5, 6, 6, 7, 8, 8, 8)
w2.2 <- c(1, 2, 3, 3, 4, 5, 5, 6, 7, 7, 7)
w3.0 <- c(1, 1, 2, 2, 3, 3, 3, 4, 5, 5, 5)

wscores.ordered <- wscores %>%
  select(all_of(names(training.order)))

w2.5.assignments <- assign.stages(
  data = as.data.frame(ifelse(wscores.ordered >= 2.5, 1, 0)),
  regions = colnames(wscores.ordered),
  stage.grouping = w2.5,
  atypical = 'NS'
)

w2.0.assignments <- assign.stages(
  data = as.data.frame(ifelse(wscores.ordered >= 2.0, 1, 0)),
  regions = colnames(wscores.ordered),
  stage.grouping = w2.0,
  atypical = 'NS'
)

w2.2.assignments <- assign.stages(
  data = as.data.frame(ifelse(wscores.ordered >= 2.2, 1, 0)),
  regions = colnames(wscores.ordered),
  stage.grouping = w2.2,
  atypical = 'NS'
)

w3.0.assignments <- assign.stages(
  data = as.data.frame(ifelse(wscores.ordered >= 3.0, 1, 0)),
  regions = colnames(wscores.ordered),
  stage.grouping = w3.0,
  atypical = 'NS'
)