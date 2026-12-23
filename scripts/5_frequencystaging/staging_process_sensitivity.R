
# NOTE: This script follows analysis/code from my previous work
# https://github.com/sotiraslab/earnest_nmf_tau_staging/blob/main/supplement/figCutoffSensitivity/adni_ordering_sensitivity.R
# Earnest et al. (2024) Alzheimer's & Dementia

# imports ======
library(cluster)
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
PATH.SCRIPT.STAGING <- '../rsource/assign_stages.R'
PATH.SCRIPT.BOOTSTRAP <- '../rsource/bootstrap_staging.R'
ROOT.OUTPUT <- '~/Desktop/atstaging'

source(PATH.SCRIPT.STAGING)
source(PATH.SCRIPT.BOOTSTRAP)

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

# run bootstrap of bootstrap ======

outer.N <- 500
bs.of.bs <- matrix(NA, nrow = outer.N, ncol = length(training.order))

# cache results
cache.file <- file.path(
  ROOT.OUTPUT,
  'bootstrap_of_bootstrap_staging',
  'training_bootstrap_of_bootstrap.rds'
  )

cached.matrix <- NULL
cached.index <- NULL
if (file.exists(cache.file)) {
  cached.matrix <- readRDS(cache.file)
  n.fillable <- min(nrow(cached.matrix), nrow(bs.of.bs))
  bs.of.bs[1:n.fillable, ] <- cached.matrix[1:n.fillable, ]
  cached.index <- 1:n.fillable
}

run.seeds <- 1:outer.N
run.seeds <- run.seeds[! run.seeds %in% cached.index]

# run!
binary.df <- as.data.frame(ifelse(wscores >= 2.5, 1, 0))

for (n in run.seeds) {
  print(sprintf("[ Running for seed %s ]", n))
  set.seed(n)
  idx <- sample(1:nrow(binary.df), size = nrow(binary.df), replace = T)
  boot <- binary.df[idx, ]
  res <- bootstrap.staging(boot, N = 5000)
  bs.of.bs[n, ] <- res$stages
}

# cache, only if new seeds ran
if (length(run.seeds) > 0) {
  saveRDS(bs.of.bs, file = cache.file)
  
  # also save as inspectable CSV
  csv.data <- as.data.frame(bs.of.bs)
  colnames(csv.data) <- training.order
  opath <- file.path(
    ROOT.OUTPUT,
    'bootstrap_of_bootstrap_staging',
    'training_bootstrap_of_bootstrap.csv'
  )
  write.csv(csv.data, opath, row.names = F)
}

# inspect unique staging sequences ======

sequences <- as.data.frame(bs.of.bs) %>%
  unite('seq', everything(), sep = "")

sort(table(sequences$seq), decreasing = T)
  
# create an adjacency matrix of regions =====

n.regions <- length(training.order)

adj <- matrix(NA, n.regions, n.regions)
for (i in 1:n.regions) {
  for (j in 1:n.regions) {
    a <- bs.of.bs[, i]
    b <- bs.of.bs[, j]
    adj[i, j] <- sum(a == b)
  }
}

adj <- as.data.frame(adj)
colnames(adj) <- training.order
rownames(adj) <- training.order

pdata <- adj %>%
  rownames_to_column('Region A') %>%
  pivot_longer(-`Region A`, names_to = 'Region B', values_to = 'Count') %>%
  mutate(`Region A` = factor(`Region A`, levels = training.order %>% rev()),
         `Region B` = factor(`Region B`, levels = training.order),
         Frequency = Count / outer.N)

ggplot(pdata, aes(x = `Region B`, y = `Region A`, fill = Frequency)) + 
  geom_tile(color='black') +
  coord_equal() +
  scale_fill_colormap() +
  theme_bw() +
  scale_x_discrete(expand = expansion(0, 0)) +
  scale_y_discrete(expand = expansion(0, 0)) +
  theme(
    axis.text.x = element_text(angle=45, hjust=1)
  )

# Ward clustering of the adjacency matrix =====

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
mean_stage <- colMeans(bs.of.bs)
stage <- setNames(rank(tapply(mean_stage, cl, mean))[as.character(cl)], names(cl))
stage

# Plot silhouette

pdata <- fit %>%
  as.data.frame()

ggplot(pdata, aes(x = k, y = silhouette)) +
  geom_line() +
  theme_bw()

# TOST (non-bootstrapped) ======

training.freq <- training.positivity / nrow(training)
n.training <- nrow(training)

thr <- 0.0524

comparisons <- t(combn(training.order, 2))
colnames(comparisons) <- c('A', 'B')
n.compare <- nrow(comparisons)

compare.df <- as.data.frame(comparisons)
compare.df$p <- NA

for (i in 1:nrow(compare.df)) {
  a <- compare.df[i, 'A']
  b <- compare.df[i, 'B']
  tost <- twoprop_test(
    p1 = training.freq[a],
    p2 = training.freq[b],
    n1 = n.training,
    n2 = n.training,
    null = c(-thr, thr),
    alternative = 'equivalence',
    effect_size = 'difference'
  )
  compare.df[i, 'p'] <- tost$p.value 
}

first.rows <- compare.df %>% group_by(A) %>% filter(row_number()==1) %>% ungroup()
regions.differ <- first.rows$p > 0.05

stages <- rep(1, nrow(first.rows) + 1)
stages[2:length(stages)] <- stages[2:length(stages)] + cumsum(regions.differ)
names(stages) <- training.order
stages

# try to pick a equivalence threshold based on Collij =====

collij.a <- c(69, 66, 55)
collij.b <- c(43, 42, 40, 36)
collij.c <- c(31, 31, 30, 28, 25, 23, 21, 20, 20, 19, 18, 18)
collij.d <- c(16, 15, 14, 13, 12, 12, 10, 7)

a.dist <- as.numeric(dist(collij.a))
b.dist <- as.numeric(dist(collij.b))
c.dist <- as.numeric(dist(collij.c))
d.dist <- as.numeric(dist(collij.d))

mean.collij.instage.dist <- mean(c(a.dist, b.dist, c.dist, d.dist))
mean.collij.instage.dist # avg % frequency difference between regions of same stage

# test code for a bootstrapped TOST ======

set.seed(123)

# Example: Difference in two proportions
x1 <- binary.df$PACFrontal
x2 <- binary.df$PACParietal

B <- 5000
boot_diffs <- replicate(B, {
  s1 <- sample(x1, length(x1), replace = TRUE)
  s2 <- sample(x2, length(x2), replace = TRUE)
  mean(s1) - mean(s2)
})

# 90% percentile confidence interval (for alpha = 0.05)
ci_90 <- quantile(boot_diffs, probs = c(0.05, 0.95))

# Check against equivalence bounds [-0.10, 0.10]
bounds <- c(-0.05, 0.05)
is_equivalent <- (ci_90[1] > bounds[1]) && (ci_90[2] < bounds[2])

ci_90
is_equivalent