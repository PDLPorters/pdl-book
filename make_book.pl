#!/usr/bin/env perl
use 5.016;
use strict;
use warnings;
use Cwd qw(abs_path);
use Getopt::Long qw(GetOptions);
use Pod::Simple::HTML;

=head1 NAME

make_book.pl - Unified HTML and PDF generator for The PDL Book

=head1 SYNOPSIS

  perl make_book.pl [--format html|pdf] [--output book.html|book.pdf]

=cut

my $format = 'html';
my $output;
GetOptions(
  'format=s' => \$format,
  'output=s' => \$output,
) or die "Usage: perl $0 [--format html|pdf] [--output FILE]\n";

die "Unsupported --format '$format' (expected 'html' or 'pdf')\n"
  unless $format eq 'html' || $format eq 'pdf';

my $book_dir = 'PDL/Book/';
my @chapters = qw(
  ../Book FirstSteps NDArray Creating NiceSlice Manipulation
  Operations Functions PGPLOT PLplot graphics_3d PP Genesis Credits
);

my @glossary = (
  [ 'Bad value',    'A sentinel value marking missing or invalid elements in an ndarray; propagated automatically by bad-value-aware PDL operations.' ],
  [ 'Broadcasting', 'Automatic alignment and looping over extra dimensions when operating on ndarrays of different shapes (formerly called threading in older PDL docs).' ],
  [ 'Dataflow',     'Live parent-child linkage between an ndarray and a slice or transform of it, so mutations to one are reflected in the other until severed.' ],
  [ 'Inplace',      'Executing a PDL operation directly into the input ndarray memory via ->inplace to avoid allocating a new output ndarray.' ],
  [ 'NDArray',      'The fundamental N-dimensional typed numeric array object in PDL (historically also called a piddle).' ],
  [ 'NiceSlice',    'Source-filter / syntax extension (PDL::NiceSlice) enabling concise slicing notation such as $a(0:5, 2:-1).' ],
  [ 'PDL::PP',      'PDL Pre-Processor: a domain-specific language for writing fast, broadcasting-aware C/XS routines over ndarrays.' ],
  [ 'Pthreads',     'POSIX multi-threading support in PDL (set_autopthread_targ) that automatically parallelizes broadcasted loops across CPU cores.' ],
  [ 'Sever',        'Breaking dataflow between a slice and its parent via ->sever, making the slice an independent physical ndarray.' ],
  [ 'Vaffine',      'A virtual affine slice sharing its parent ndarray memory with custom offset and strides rather than owning a contiguous buffer.' ],
);

my @index_terms = qw(
  pdl zeroes ones sequence xvals yvals rvals dims nelem info
  slice NiceSlice sever copy inplace badflag setbadif
  sumover avg sum prod min max minimum maximum
  dog cat glue append transpose mv reorder dummy
  PDL::PP set_autopthread_targ
);

my (@toc, @sections_html, %index_links);

for my $idx (0 .. $#chapters) {
  my $ch   = $chapters[$idx];
  my $path = $book_dir . $ch . '.pod';
  next unless -e $path;

  open my $fh, '<:raw', $path or die "Cannot open $path: $!";
  local $/;
  my $pod = <$fh>;
  close $fh;

  # Rewrite relative image src paths in =for html blocks to point into PDL/Book/
  $pod =~ s{(<img\b[^>]*\bsrc=")(?!PDL/Book/|https?://)([^"]+")}{$1$book_dir$2}gix;

  my $html = '';
  my $parser = Pod::Simple::HTML->new;
  $parser->html_header_before_title('');
  $parser->html_header_after_title('');
  $parser->html_footer('');
  $parser->output_string(\$html);
  $parser->parse_string_document($pod);

  $html =~ s/\A.*?<body[^>]*>//is;
  $html =~ s{</body>.*\z}{}is;

  my $chap_id = sprintf('ch-%02d-%s', $idx + 1, lc($ch));
  $chap_id =~ s/[^a-z0-9-]+/-/g;

  my $title = $ch;
  if ($html =~ m{<h1[^>]*>(.*?)</h1>}is) {
    ($title = $1) =~ s/<[^>]+>//g;
    $title =~ s/^\s+|\s+$//g;
  }

  push @toc, { id => $chap_id, title => $title };

  for my $term (@index_terms) {
    if (!$index_links{$term} && $html =~ /\b\Q$term\E\b/) {
      $index_links{$term} = { id => $chap_id, title => $title };
    }
  }

  push @sections_html, qq{<section class="chapter" id="$chap_id">\n$html\n</section>};
}

my $toc_html = join("\n", map {
  qq{    <li><a href="#$_->{id}">$_->{title}</a></li>}
} @toc);

my $glossary_html = join("\n", map {
  qq{    <dt>$_->[0]</dt>\n    <dd>$_->[1]</dd>}
} @glossary);

my $index_html = join("\n", map {
  my $ref = $index_links{$_};
  qq{    <li><code>$_</code> &mdash; <a href="#$ref->{id}">$ref->{title}</a></li>}
} sort { lc($a) cmp lc($b) } keys %index_links);

my $full_html = <<"HTML";
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>The PDL Book</title>
<style>
  \@page {
    size: letter;
    margin: 0.85in 0.8in;
    \@bottom-center { content: counter(page); font-family: system-ui, sans-serif; font-size: 9pt; color: #666; }
  }
  body {
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Georgia, serif;
    line-height: 1.55;
    color: #1f2328;
    max-width: 820px;
    margin: 0 auto;
    padding: 24px;
    font-size: 11pt;
  }
  .cover {
    text-align: center;
    padding: 80px 20px 60px;
    border-bottom: 2px solid #0969da;
    margin-bottom: 32px;
    page-break-after: always;
  }
  .cover img { max-width: 240px; margin-bottom: 24px; }
  .cover h1 { font-size: 32pt; margin: 0 0 12px; color: #0b2545; border: none; }
  .cover p { font-size: 13pt; color: #57606a; }
  nav.toc {
    background: #f6f8fa;
    border: 1px solid #d0d7de;
    border-radius: 8px;
    padding: 20px 28px;
    margin: 24px 0 36px;
    page-break-after: always;
  }
  nav.toc h2 { margin-top: 0; color: #0b2545; border-bottom: 1px solid #d0d7de; padding-bottom: 8px; }
  nav.toc ol { padding-left: 22px; }
  nav.toc li { margin: 6px 0; }
  nav.toc a { color: #0969da; text-decoration: none; }
  nav.toc a:hover { text-decoration: underline; }
  section.chapter { page-break-before: always; }
  h1, h2, h3 { color: #0b2545; page-break-after: avoid; }
  h1 { border-bottom: 2px solid #d0d7de; padding-bottom: 6px; font-size: 20pt; }
  h2 { font-size: 15pt; margin-top: 24px; }
  h3 { font-size: 12.5pt; }
  pre {
    background: #f6f8fa;
    border: 1px solid #d0d7de;
    border-radius: 6px;
    padding: 12px 14px;
    overflow-x: auto;
    font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
    font-size: 9pt;
    line-height: 1.4;
    page-break-inside: avoid;
  }
  code {
    font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
    background: #f3f4f6;
    padding: 1px 4px;
    border-radius: 3px;
    font-size: 9.5pt;
  }
  pre code { background: none; padding: 0; }
  img { max-width: 100%; height: auto; display: block; margin: 16px auto; }
  dl.glossary dt { font-weight: 700; color: #0b2545; margin-top: 12px; }
  dl.glossary dd { margin: 4px 0 10px 20px; }
  ul.index { columns: 2; column-gap: 28px; list-style: none; padding-left: 0; }
  ul.index li { margin: 4px 0; break-inside: avoid; }
  ul.index a { color: #0969da; text-decoration: none; }
</style>
</head>
<body>
<div class="cover">
  <img src="PDL/Book/logo2.png" alt="PDL Logo">
  <h1>The PDL Book</h1>
  <p>Perl Data Language &mdash; Scientific Computing &amp; N-Dimensional Arrays in Perl</p>
</div>

<nav class="toc">
  <h2>Table of Contents</h2>
  <ol>
$toc_html
    <li><a href="#glossary">Glossary</a></li>
    <li><a href="#index">Index</a></li>
  </ol>
</nav>

@{[ join("\n", @sections_html) ]}

<section class="chapter" id="glossary">
  <h1>Glossary</h1>
  <dl class="glossary">
$glossary_html
  </dl>
</section>

<section class="chapter" id="index">
  <h1>Index</h1>
  <ul class="index">
$index_html
  </ul>
</section>
</body>
</html>
HTML

my $html_out = ($format eq 'html' && defined $output) ? $output : 'book.html';
open my $out, '>:raw', $html_out or die "Cannot write $html_out: $!";
print {$out} $full_html;
close $out;
print "Generated $html_out (" . scalar(@toc) . " chapters + Glossary + Index)\n";

if ($format eq 'pdf') {
  my $pdf_out = $output // 'book.pdf';
  my ($chrome) = grep { -x $_ } (
    '/usr/bin/google-chrome', '/usr/bin/google-chrome-stable',
    '/opt/google/chrome/chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser',
  );
  die "No headless Chrome/Chromium binary found for --format pdf\n" unless $chrome;
  my $abs_html = abs_path($html_out);
  my @cmd = (
    $chrome, '--headless=new', '--disable-gpu', '--no-sandbox',
    "--print-to-pdf=$pdf_out", '--no-pdf-header-footer',
    "file://$abs_html",
  );
  system(@cmd) == 0 or die "Chrome PDF rendering failed ($?)\n";
  print "Generated $pdf_out\n";
}
