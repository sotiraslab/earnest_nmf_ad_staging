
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

regional_positivity <- function(data, cutoff) {
  thr <- ifelse(data >= cutoff, 1, 0)
  return (colSums(thr))
}

training.positivity<- sort(regional_positivity(wscores, 2.5), decreasing = T)
training.order <- names(training.positivity)
wscores <- wscores %>%
  select(all_of(training.order))

# bootstrap estimates of positivity frequency =====

set.seed(42)
N <- 5000
binary.df <- as.data.frame(wscores >= 2.5, 1, 0)
boot.pos.data <- matrix(NA, nrow = N, ncol = length(training.order))

for (n in 1:N) {
  idx <- sample(1:nrow(binary.df), size = nrow(binary.df), replace = T)
  boot <- binary.df[idx, ]
  boot.pos <- colSums(boot)
  boot.pos.data[n, ] <- boot.pos 
}

boot.pos.data <- as.data.frame(boot.pos.data)
colnames(boot.pos.data) <- training.order

pdata <- data.frame(
  Region = factor(training.order, levels = training.order %>% rev()),
  Observed = training.positivity,
  CILow = apply(boot.pos.data, 2, function(x) quantile(x, 0.025)),
  CIHigh = apply(boot.pos.data, 2, function(x) quantile(x, 0.975))
)

ggplot(pdata, aes(x = Observed, y = Region, xmin = CILow, xmax = CIHigh)) +
  geom_pointrange()

# copy in bootstrap staging code =====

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
    stages = stages
  )
  
  return(output)
}

# run bootstrap of bootstrap ======

outer.N <- 100
output <- matrix(NA, nrow = outer.N, ncol = length(training.order))

binary.df <- as.data.frame(ifelse(wscores >= 2.5, 1, 0))

set.seed(42)
for (n in 1:outer.N) {
  print(n)
  idx <- sample(1:nrow(binary.df), size = nrow(binary.df), replace = T)
  boot <- binary.df[idx, ]
  res <- bootstrap.staging(boot, N = 5000)
  output[n, ] <- res$stages
}

# ======

sequences <- as.data.frame(output) %>%
  unite('seq', everything(), sep = "")
  
# =======

adj <- matrix(NA, 11, 11)
for (i in 1:11) {
  for (j in 1:11) {
    a <- output[, i]
    b <- output[, j]
    adj[i, j] <- sum(a == b)
  }
}

adj <- as.data.frame(adj)
colnames(adj) <- training.order
rownames(adj) <- training.order

pdata <- adj %>%
  rownames_to_column('RegionA') %>%
  pivot_longer(-RegionA, names_to = 'RegionB', values_to = 'Count') %>%
  mutate(RegionA = factor(RegionA, levels = training.order %>% rev()),
         RegionB = factor(RegionB, levels = training.order))

ggplot(pdata, aes(x = RegionB, y = RegionA, fill = Count)) + 
  geom_tile(color='black') +
  coord_equal() +
  scale_fill_colormap('viridis') +
  theme_bw() +
  scale_x_discrete(expand = expansion(0, 0)) +
  scale_y_discrete(expand = expansion(0, 0)) +
  theme(
    axis.text.x = element_text(angle=45, hjust=1)
  )

# =======

library(cluster)

S <- adj / outer.N
D  <- as.dist(1 - S)
hc <- hclust(as.dist(1 - S), method = "ward.D2")

ks <- 2:10
fit <- t(sapply(ks, function(k) {
  cl <- cutree(hc, k)
  M  <- outer(cl, cl, "==")
  c(k = k,
    silhouette = mean(silhouette(cl, D)[, "sil_width"]),
    error = mean((S - M)[lower.tri(S)]^2))  # distance from stability matrix
}))
fit

best_k <- fit[which.max(fit[, "silhouette"]), "k"]
cl <- cutree(hc, best_k)

# Co-assignment ignores order, so restore it using mean bootstrap stage
mean_stage <- colMeans(output)
stage <- setNames(rank(tapply(mean_stage, cl, mean))[as.character(cl)],
                  names(cl))
stage
