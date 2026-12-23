version 1.0
workflow jgi_genomad {
    input {
        Boolean genomad_execute = true
        File input_fasta
        String container = "library.jgi.doe.gov:5050/dsi-public/img/imgap-genomad:1.0.0"
        Int len_cutoff = 2000
        String db_dir = "/refdata/genomad_db/"
        Int threads = 1
    }
  
  call run_genomad {
    input:
    genomad_execute = genomad_execute,
    input_fasta = input_fasta,
    container = container,
    len_cutoff = len_cutoff,
    db_dir = db_dir,
    threads = threads
  }

  output {
    File? virus_summary = run_genomad.virus_summary
    File? plasmid_summary = run_genomad.plasmid_summary
    File? aggregated_class = run_genomad.aggregated_class
    File info = run_genomad.std_out
  }
}

task run_genomad {
    input {
        Boolean genomad_execute
        File   input_fasta
        Int    len_cutoff 
        String db_dir 
        Int    threads 
        String container
        String agg_class = "genomad_aggregated_classification.tsv"
        String plas_sum = "genomad_plasmid_summary.tsv"
        String vir_sum = "genomad_virus_summary.tsv"
    }
  command <<<
    set -euo pipefail
    # echo ~{len_cutoff}
    if [[ "~{genomad_execute}" = true ]]
     then 
     echo "starting genomad"
      /usr/local/bin/_entrypoint.sh \
      genomad.sh \
            --len_cutoff ~{len_cutoff} \
            --database_dir ~{db_dir} \
            --threads ~{threads} \
            ~{input_fasta}
      
      # allow for glob / recursive search of files moved by genomad.sh
      shopt -s globstar 
      # file tree should be jgi_genomad/{execution_id}/call-run_genomad/execution/outputs.tsv 
      # if running just genomad.wdl, files end up in call-run_genomad/ instead of in execution/
      for f in ../../**/*.tsv; do
        if [[ -f "$f" && ! "$f" -ef "./$(basename "$f")" ]]; then
          mv "$f" .
        fi
      done
      
      # move and rename files output from genomad.sh script so that cromwell can find them
      for f in *classification.tsv; do
        if [[ -f "$f" && ! "$f" -ef "~{agg_class}" ]]; then
          mv "$f" ~{agg_class}
        fi
      done
      for f in *plasmid_summary.tsv; do
        if [[ -f "$f" && ! "$f" -ef "~{plas_sum}" ]]; then
          mv "$f" ~{plas_sum}
        fi
      done
      for f in *virus_summary.tsv; do
        if [[ -f "$f" && ! "$f" -ef "~{vir_sum}" ]]; then
          mv "$f" ~{vir_sum}
        fi
      done

    else
      echo "skipping genomad"
      echo "NA" > ~{agg_class}
      echo "NA" > ~{plas_sum}
      echo "NA" > ~{vir_sum}
    fi
    echo "finished run_genomad"
  >>>

  runtime {
    runtime_minutes: "90"
    memory: "86G"
    docker: container
  }

  output {
    File? aggregated_class = "~{agg_class}"
    File? plasmid_summary = "~{plas_sum}"
    File? virus_summary = "~{vir_sum}"
    File std_out = stdout()
  }
}
